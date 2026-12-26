extends TestCase
## The polar bear's village: selling ice pays toward buildings, deeper ice
## gives the building its colour, the bear rides over to build, the village
## is saved, and the owl announces finds in the museum.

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
	check_near(village.toward, 60.0, 0.01, "the 60 L sold count toward the town")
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
	check_eq(b.kind, &"fire_pit", "the town starts with its fire pit")
	check(b.block_count() >= 20, "the fire pit has a ring of blocks")
	var plot: Vector3 = view.layout().plot(0)
	var rim: float = view.layout().rim_distance()
	check(Vector2(plot.x, plot.z).length() > rim + 2.0, "the village is past the pit rim")
	var config: VillageConfig = village.config
	var saved: Array[float] = [config.leave_delay, config.build_seconds, config.walk_speed]
	config.leave_delay = 0.01
	config.build_seconds = 0.3
	config.walk_speed = 40.0
	for i: int in 1500:
		if not view.is_bear_away():
			break
		await wait_frames(1)
	config.leave_delay = saved[0]
	config.build_seconds = saved[1]
	config.walk_speed = saved[2]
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
	var n: int = village.max_buildings()
	var homes: int = village.config.plan.filter(func(k: StringName) -> bool: return k in VillageBuildings.HOMES).size()
	check(layout.home_spot_count() >= homes, "a spot for every home")
	for kind: StringName in village.config.tall_spots:
		check_eq(village.config.tall_spots[kind].size(), village.config.plan.count(kind), "a spot for every %s" % kind)
	for i: int in n:
		var pi: Vector3 = layout.plot(i)
		check(Vector2(pi.x, pi.z).length() > layout.rim_distance() + 2.0, "building %d is past the rim" % i)
		for j: int in i:
			var both: float = VillageBuildings.footprint(village.kind_of(i)) + VillageBuildings.footprint(village.kind_of(j))
			if village.kind_of(i) == &"town_square" or village.kind_of(j) == &"town_square":
				both = 0.0  # the square is flat paving under the fire pit
			var gap: float = pi.distance_to(layout.plot(j))
			check(gap > both + 0.3 or gap < 0.01 and both == 0.0,
					"%s %d and %s %d are %.1f m apart" % [village.kind_of(i), i, village.kind_of(j), j, gap])


func test_owl_announces_finds_in_the_museum() -> void:
	var museum: Museum = level.get_node("Museum") as Museum
	check(museum != null, "the museum is in the level")
	var find: SpecimenDefinition = GameSession.collection.all_definitions()[0]
	GameSession.specimen.specimen_freed.emit(find, 90.0, 123)
	check(museum.owl.speaking.contains(find.display_name), "the owl announces the find")
	check(museum.owl.speaking.contains("$123"), "and what it paid")


func test_town_plan_and_pace() -> void:
	var config: VillageConfig = village.config
	for kind: StringName in [&"fire_pit", &"town_square", &"ice_tower", &"lodge", &"great_hall"]:
		check(kind in config.plan, "the town has a %s" % kind)
		check_eq(config.plan.count(kind), 1, "only one %s" % kind)
	check_eq(village.kind_of(0), &"fire_pit", "first the fire pit")
	check_eq(village.kind_of(village.max_buildings() - 1), &"stadium", "the stadium finishes the town")
	var total: float = 0.0
	for i: int in village.max_buildings():
		total += config.first_building_litres * pow(config.building_growth, i)
	check(total > 300000.0 and total < 600000.0, "the whole town takes the whole dig (%.0f L)" % total)
	check(village.max_buildings() >= 40, "a big town (Avery)")
	check(config.first_building_litres >= 300.0, "no building after the first pack or two")
	for i: int in village.max_buildings():
		var kind: StringName = village.kind_of(i)
		check(not VillageBuildings.blocks(kind).is_empty(), "%s has blocks" % kind)
		var path: PackedVector3Array = site.view.layout().path_to_plot(i)
		check(path.size() >= 3, "the bear has a path to building %d" % i)


func test_town_waits_for_deeper_ice() -> void:
	var caps: PackedInt32Array = village.config.buildings_per_layer
	check_eq(caps.size(), GameSession.pit.config.layers.size(), "a cap for every layer")
	check_eq(caps[caps.size() - 1], village.max_buildings(), "the deepest ice finishes the town")
	village.host_add_sale(100000.0, 1)  # lots of Firn: about what 6 m of digging sells
	check_eq(village.buildings.size(), caps[1], "Firn ice builds only %d buildings" % caps[1])
	check(village.waits_for_deeper_ice(), "the bear waits for deeper ice")
	check_eq(village.grade_needed(), 2, "it needs Glacier Ice next")
	check_near(village.next_fraction(), village.config.waiting_fraction, 0.001, "the next building stops short of done")
	check_near(village.toward, village.needed(), 0.01, "only the waiting building's ice is kept (B-029)")
	village.host_add_sale(1.0, 2)
	check_eq(village.buildings.size(), caps[1] + 1, "Glacier Ice finishes only the waiting building, not the next ones too")
	check_near(village.toward, 1.0, 0.01, "the Glacier Ice starts the next one")
	check(caps[1] - caps[0] >= 6, "Firn builds a good part of the town (Avery)")
	for i: int in range(1, caps.size()):
		check(caps[i] - caps[i - 1] >= 5, "every deeper layer builds 5 or more buildings")


func test_buildings_rise_in_stages() -> void:
	var view: VillageView = site.view
	var trip: float = village.trip_litres()
	check_near(IceWeight.lbs(trip), 750.0, 0.01, "the bear goes to build every 750 lbs (Avery: between 500 and 1000)")
	var saved_first: float = village.config.first_building_litres
	village.config.first_building_litres = trip * 4.0  # a building that takes four trips
	village.host_add_sale(trip * 0.9, 2)
	check(not view.is_bear_away(), "less than 750 lbs stored: the bear waits")
	check_eq(view.building_nodes().size(), 0, "nothing started yet")
	village.host_add_sale(trip * 1.1, 2)
	check_eq(village.buildings.size(), 0, "half paid: not finished")
	check_near(village.next_fraction(), 0.5, 0.001, "half of the next building paid for")
	check_near(village.built_fraction(), 0.5, 0.001, "two trips' worth to build")
	check_eq(village.next_grade, 2, "its ice so far")
	check_eq(view.building_nodes().size(), 1, "the next building is on the plot")
	check(view.is_bear_away(), "750 lbs stored: the bear goes to build")
	console.execute("village_finish")
	var b: VillageBuilding = view.building_nodes()[0]
	check_eq(b.blocks_shown(), b.blocks_at(0.5), "half of its blocks are up")
	check(b.blocks_shown() > 0 and b.blocks_shown() < b.block_count(), "partly built")
	check(not (b.get_node("Body") as StaticBody3D).collision_layer, "no wall to bump into yet")
	SaveService.save_now()
	console.execute("village_clear")
	check(SaveService.load_into_session(), "save loads")
	check(not view.is_bear_away(), "a loaded partial building needs no trip")
	check_eq(view.building_nodes().size(), 1, "the partly built building is back")
	check_eq(view.building_nodes()[0].blocks_shown(), view.building_nodes()[0].blocks_at(0.5), "as far as it got")
	village.host_add_sale(trip * 2.0 + trip * 0.5, 4)
	check_eq(village.buildings.size(), 1, "finished once enough is sold")
	check_eq(village.buildings[0], 4, "in the deepest ice sold for it")
	check_near(village.toward, trip * 0.5, 0.01, "the rest counts toward the next building")
	console.execute("village_finish")
	check_eq(view.building_nodes()[0].blocks_shown(), view.building_nodes()[0].block_count(), "first building finished")
	check_eq(view.building_nodes().size(), 1, "less than 750 lbs left over: the next one isn't started")
	village.host_add_sale(trip * 0.2, 0)
	check(not view.is_bear_away(), "the bear waits for 750 lbs")
	village.host_add_sale(trip * 0.4, 0)
	check(view.is_bear_away(), "a few sales later it goes to build")
	check_eq(view.building_nodes().size(), 2, "and starts the next building")
	village.config.first_building_litres = saved_first


func test_lampposts_spread_out_and_grow_with_the_town() -> void:
	var decor: VillageDecor = site.view.decor
	check_eq(decor.lamp_count(), 0, "no lampposts before Town Street Lamps")
	GameSession.upgrades.host_unlock(&"town_lamps")
	var first: int = decor.lamp_count()
	check_eq(first, village.config.first_lamps, "a few lampposts from the start")
	console.execute("village_build 41 6")
	site.view.finish_all()
	await wait_frames(2)
	check(decor.lamp_count() >= first + 10, "more as the bear builds (%d)" % decor.lamp_count())
	var layout: VillageLayout = site.view.layout()
	var spots: Array[Vector3] = []
	for lamp: Dictionary in decor.lamp_plan():
		spots.append(lamp["pos"])
	for i: int in spots.size():
		for j: int in i:
			check(spots[i].distance_to(spots[j]) >= village.config.lamp_spacing, "lampposts %d and %d apart" % [i, j])
		for b: int in village.config.plan.size():
			check(spots[i].distance_to(layout.plot(b)) > VillageBuildings.footprint(village.config.plan[b]), "lamppost %d clear of building %d" % [i, b])
	for i: int in spots.size() - 2:  # never three in a row in one line
		var a: Vector3 = (spots[i + 1] - spots[i]).normalized()
		var b: Vector3 = (spots[i + 2] - spots[i + 1]).normalized()
		check(absf(a.dot(b)) < 0.995, "lampposts %d to %d are not in one line" % [i, i + 2])


func test_posters_hang_on_the_pole_then_lampposts_and_the_lodge() -> void:
	var decor: VillageDecor = site.view.decor
	GameSession.upgrades.host_unlock(&"recruiting_posters")
	check_eq(decor.posters().size(), 1, "one poster on the town pole at first")
	GameSession.upgrades.host_unlock(&"town_lamps")
	var on_lamps: int = decor.posters().size()
	check_eq(on_lamps, 4, "then on both sides of every third lamppost")
	console.execute("village_build 41 6")
	site.view.finish_all()
	await wait_frames(2)
	var on_lodge: int = 0
	for poster: Node3D in decor.posters():
		if poster.get_parent() is VillageBuilding and (poster.get_parent() as VillageBuilding).kind == &"lodge":
			on_lodge += 1
	check_eq(on_lodge, 2, "two on the lodge's front wall")
	check(decor.posters().size() > on_lamps + 2, "and on more lampposts")
