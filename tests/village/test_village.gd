extends TestCase
## The polar bear's village: selling ice pays toward buildings, deeper ice
## gives the building its colour, the bear rides over to build, the village
## is saved, and the owl's museum stands around the find board.

var level: Node3D = null
var village: VillageService = null
var site: VillageSite = null
var console: CheatConsole = null


func before_each() -> void:
	SaveService.save_dir = "user://test_saves"
	SaveService.delete_save()
	level = (load("res://levels/pit_site.tscn") as PackedScene).instantiate() as Node3D
	tree.root.add_child(level)
	await wait_frames(3)
	GameSession.pit.host_start_pit(4242)
	await wait_frames(2)
	village = level.get_node("%VillageService") as VillageService
	site = level.get_node("Village") as VillageSite
	console = level.get_node("%CheatConsole") as CheatConsole


func after_each() -> void:
	SaveService.delete_save()
	level.queue_free()
	await wait_frames(2)


func test_grade_from_value_per_litre() -> void:
	check_eq(village.grade_for_rate(-1.0), -1, "unknown")
	check_eq(village.grade_for_rate(1.0), 0, "top layer")
	check_eq(village.grade_for_rate(7.0), 3, "blue ice")
	check_eq(village.grade_for_rate(6.5), 2, "a mix rounds down")
	check_eq(village.grade_for_rate(35.0), village.layer_count() - 1, "deepest layer")


func test_selling_ice_builds_in_the_deepest_colour() -> void:
	var inv: InventoryService = GameSession.inventory
	var peer: int = Net.local_peer_id()
	inv.host_add_ice(peer, 50.0, 50.0)  # top layer ice
	inv.host_add_ice(peer, 10.0, 70.0)  # a little blue ice (x7)
	check(absf(inv.get_best_rate(peer) - 7.0) < 0.01, "pack remembers its best ice")
	var needed: float = village.needed()
	GameSession.economy.request_sell()
	check(inv.get_litres(peer) < 0.01, "pack sold")
	check_eq(inv.get_best_rate(peer), -1.0, "empty pack forgets its best ice")
	check(village.toward > 0.0 or village.buildings.size() > 0, "the sale counts toward the village")
	if village.buildings.is_empty():
		village.host_add_sale(village.needed() - village.toward, 0)
	check_eq(village.buildings.size(), 1, "first building once enough is sold")
	check_eq(village.buildings[0], 3, "built of the blue ice sold since the last building")
	check_eq(village.best_grade, 3, "the bear has blue ice now")
	village.host_add_sale(village.needed() - village.toward, 1)
	check_eq(village.buildings[1], 1, "next building uses only what was sold since")
	check(village.needed() > needed, "each building needs more than the last")


func test_bucket_lift_sales_count() -> void:
	var before: float = village.toward
	GameSession.economy.host_sell_ice(40.0, &"lift", 10.0)  # 4x value: glacier ice
	check(village.toward > before or village.buildings.size() > 0, "lift sale counted")
	check_eq(village.best_grade, 2, "lift ice grade from its value per litre")


func test_bear_rides_over_and_builds() -> void:
	var view: VillageView = site.view
	console.execute("village_build 1 4")
	check_eq(view.building_nodes().size(), 1, "building placed")
	var b: VillageBuilding = view.building_nodes()[0]
	check(view.is_bear_away(), "the bear left the stand")
	check(b.block_count() > 50, "an igloo has lots of blocks")
	var plot: Vector3 = view.layout().plot(0)
	var rim: float = view.layout().rim_distance()
	check(Vector2(plot.x, plot.z).length() > rim + 2.0, "the village is past the pit rim")
	var config: VillageConfig = village.config
	var saved: Array[float] = [config.leave_delay, config.build_seconds, config.zip_speed, config.walk_speed, config.climb_speed]
	config.leave_delay = 0.01
	config.build_seconds = 0.3
	config.zip_speed = 60.0
	config.walk_speed = 40.0
	config.climb_speed = 40.0
	for i: int in 400:
		if not view.is_bear_away():
			break
		await wait_frames(1)
	config.leave_delay = saved[0]
	config.build_seconds = saved[1]
	config.zip_speed = saved[2]
	config.walk_speed = saved[3]
	config.climb_speed = saved[4]
	check(not view.is_bear_away(), "the bear came back")
	check((b.get_node("Blocks") as MultiMeshInstance3D).multimesh.visible_instance_count == b.block_count(),
			"the building is finished")
	check(view.bear.global_position.distance_to(site.stand_view.global_position) < 1.5, "bear back at the stand")


func test_village_is_saved() -> void:
	console.execute("village_build 3 5")
	await wait_frames(90)  # the bear is on its way
	console.execute("village_finish")
	await wait_frames(5)
	check(not site.view.is_bear_away(), "finish sends the bear home")
	check(site.view.bear.global_position.distance_to(site.stand_view.global_position) < 1.5, "and it stays there")
	SaveService.save_now()
	console.execute("village_clear")
	check_eq(village.buildings.size(), 0, "cleared")
	check_eq(site.view.building_nodes().size(), 0, "buildings gone")
	check(SaveService.load_into_session(), "save loads")
	check_eq(village.buildings.size(), 3, "buildings back")
	check_eq(village.buildings[2], 5, "with their ice")
	check_eq(site.view.building_nodes().size(), 3, "shown again")
	check(not site.view.is_bear_away(), "loaded buildings need no trip")


func test_plots_never_overlap() -> void:
	var layout: VillageLayout = site.view.layout()
	for i: int in village.config.max_buildings:
		for j: int in i:
			var gap: float = layout.plot(i).distance_to(layout.plot(j))
			check(gap > 3.5, "plots %d and %d are %.1f m apart" % [i, j, gap])


func test_museum_around_the_board() -> void:
	var board: FindBoard = level.get_node("FindBoard") as FindBoard
	var museum: Museum = board.get_node("Museum") as Museum
	check(museum != null, "museum built around the board")
	var find: SpecimenDefinition = GameSession.collection.all_definitions()[0]
	GameSession.specimen.specimen_freed.emit(find, 90.0, 123)
	check(museum.owl.speaking.contains(find.display_name), "the owl announces the find")
	check(museum.owl.speaking.contains("$123"), "and what it paid")
