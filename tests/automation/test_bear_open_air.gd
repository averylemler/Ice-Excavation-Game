extends TestCase
## Bears only go through open air (BUGS B-040 and B-041, Avery: "All bears can only walk
## through areas that are open air. They cannot walk through the ice or the
## ground"), diggers dig a staircase of ladders instead of a straight shaft,
## a digger over air a player dug climbs down instead of floating, haulers
## fetch from a stopped (full) digger first, Hauling Sledges count for
## digger ice too, and haulers carry sawn blocks left on the floor to the shop.

var level: Node3D = null
var workers: WorkerService = null
var terrain: PitTerrain = null


func before_each() -> void:
	SaveService.save_dir = "user://test_saves"
	SaveService.delete_save()
	level = (load("res://levels/pit_site.tscn") as PackedScene).instantiate() as Node3D
	tree.root.add_child(level)
	await wait_frames(3)
	GameSession.pit.host_start_pit(4242)
	workers = GameSession.workers
	terrain = GameSession.ice.block as PitTerrain
	await wait_for_loading_screen(level)
	var village: VillageService = GameSession.village
	while not workers.hire_unlocked() and not village.waits_for_deeper_ice() and not village.is_complete():
		village.host_add_sale(village.needed(), 1)
	GameSession.economy.host_add_money(5000, &"test")
	workers.request_hire()
	workers.request_hire()


func after_each() -> void:
	SaveService.delete_save()
	level.queue_free()
	await wait_frames(2)


# A spot inside the rim, clear of the camp and of buried finds near `depth` m down.
func _clear_spot(depth: float) -> Vector2:
	var pit: PitConfig = GameSession.pit.config
	var c: Vector2 = PitOutline.centre(pit)
	for i: int in 24:
		var angle: float = PI * 0.5 + i * 0.27
		var try: Vector2 = c + Vector2(cos(angle), sin(angle)) * (PitOutline.radius_at(pit, angle) - 5.0)
		var deep: Vector3 = terrain.to_global(Vector3(try.x, terrain.surface_y() - depth, try.y))
		if not pit.camp_rect().grow(3.0).has_point(try) and not GameSession.cave_ins._near_find(deep):
			return try
	return Vector2.INF


# Fails the test where a path's walking points or ladders are inside ice.
func _check_open_air(path: Dictionary, what: String) -> void:
	var points: PackedVector3Array = path["points"]
	var floors: WorkerFloors = workers.paths.floors
	for i: int in points.size():
		var head: Vector3 = points[i] + Vector3.UP * 0.8
		check(not floors.solid(head), "%s: point %d has open air above it (%s)" % [what, i, points[i]])
	for climb: Dictionary in path["climbs"] as Array:
		var foot: Vector3 = climb["foot"]
		var height: float = climb["height"]
		check(floors.open_between(foot, foot.y + height - 1.0), "%s: the ladder at %s stands in open air" % [what, foot])


# Digs bear 1's staircase until it is `depth` m deep (no hauler: it sells its own ice).
func _dig_stairs(depth: float) -> void:
	var top: float = workers.bears[1]["top"]
	for i: int in 2000:
		var dig_y: float = workers.bears[1]["dig_y"]
		if top - dig_y >= depth:
			return
		workers._apply_dig(1, 1.0e9)


func test_no_path_into_a_sealed_pocket_in_the_ice() -> void:
	var spot: Vector2 = _clear_spot(6.0)
	check(spot != Vector2.INF, "found a spot clear of finds")
	var floor_y: float = terrain.surface_y() - 6.0
	var pocket: CarveOp = CarveOp.create(Vector3(spot.x, floor_y + 1.3, spot.y), 1.5, 0.0, 0, 0.0, 0.0)
	GameSession.ice.host_machine_carve(pocket)
	var inside: Vector3 = terrain.to_global(Vector3(spot.x, floor_y + 0.1, spot.y))
	var path: Dictionary = workers.paths.find(workers.shop_world(), inside, [] as Array[Dictionary])
	check(not (path["found"] as bool), "no way into ice-locked air (the old paths walked straight through the ice)")
	check_eq((path["points"] as PackedVector3Array).size(), 0, "and no points to walk")


func test_digger_digs_a_staircase_of_ladders_not_a_shaft() -> void:
	var spot: Vector2 = _clear_spot(8.0)
	workers.marks.request_mark(terrain.to_global(Vector3(spot.x, RobotBore.start_y(terrain, spot), spot.y)))
	workers.request_assign(1, WorkerService.Role.DIGGER)
	var config: WorkerConfig = workers.config
	_dig_stairs(config.stair_stage_height * 3.0 + 0.5)
	var top: float = workers.bears[1]["top"]
	var stages: Array[Vector2] = []
	for k: int in 4:
		stages.append(WorkerStairs.stage_spot(config, spot, k))
	check(stages[1].distance_to(stages[0]) > 0.5 and stages[2].distance_to(stages[1]) > 0.5, "each stage moves across")
	for k: int in range(1, 4):  # the landing left by the stage above each one
		var landing: Vector2 = stages[k - 1] + (stages[k - 1] - stages[k]).normalized() * 0.4
		var landing_y: float = WorkerStairs.stage_top(config, top, k)
		check(terrain.sample(Vector3(landing.x, landing_y - 0.4, landing.y)) < 0.0,
			"stage %d's landing is still ice underfoot" % k)
		check(terrain.sample(Vector3(landing.x, landing_y + 0.6, landing.y)) >= 0.0, "with open air above it")
	var ladders: Array[Dictionary] = GameSession.machines.ladders
	check(ladders.size() >= 3, "a ladder in every finished stage (%d)" % ladders.size())
	var path: Dictionary = workers.paths.find(workers.shop_world(), workers.dig_world(1), ladders)
	check(path["found"] as bool, "a hauler can get down to the digger")
	var fresh: int = 0
	for climb: Dictionary in path["climbs"] as Array:
		fresh += 1 if climb["new"] else 0
	check(fresh <= 1, "using the digger's ladders (%d new)" % fresh)
	check((path["climbs"] as Array).size() >= 3, "down the staircase of ladders")
	_check_open_air(path, "down the staircase")


func test_digger_over_dug_air_climbs_down_instead_of_floating() -> void:
	var spot: Vector2 = _clear_spot(5.0)
	workers.marks.request_mark(terrain.to_global(Vector3(spot.x, RobotBore.start_y(terrain, spot), spot.y)))
	workers.request_assign(1, WorkerService.Role.DIGGER)
	_dig_stairs(1.0)
	var dig_y: float = workers.bears[1]["dig_y"]
	var under: Vector2 = WorkerStairs.spot_at(workers.config, spot, workers.bears[1]["top"] as float, dig_y)
	var tunnel: CarveOp = CarveOp.create(Vector3(under.x, dig_y - 1.2, under.y), 1.4, 0.0, 0, 0.0, 0.0)
	GameSession.ice.host_machine_carve(tunnel)  # a player digs out the ice under the bear
	workers._apply_dig(1, 0.0)
	var now: float = workers.bears[1]["dig_y"]
	check(now < dig_y - 1.5, "it climbed down to the floor below (%.1f m lower)" % (dig_y - now))
	check(terrain.sample(Vector3(under.x, now - 0.3, under.y)) < 0.0, "and stands on ice")


func test_hauler_fetches_a_full_digger_first_and_sledges_count() -> void:
	GameSession.upgrades.host_unlock(&"ice_hopper")
	var hopper: HopperService = GameSession.hopper
	var pit: PitConfig = GameSession.pit.config
	var c: Vector2 = PitOutline.centre(pit)
	var r: float = PitOutline.radius_at(pit, PI) + 4.0
	hopper.host_build(terrain.to_global(Vector3(c.x - r, terrain.surface_y(), c.y)), 0.0)
	hopper.host_add(hopper.host_room() * 0.9, hopper.host_room() * 0.9)
	workers.request_assign(0, WorkerService.Role.HAULER)
	workers.request_assign(1, WorkerService.Role.DIGGER)
	for i: int in 200:
		if workers.pile_full(1):
			break
		workers._apply_dig(1, 1.0e9)
	check(workers.pile_full(1), "the digger's pile is full: it stopped")
	check(hopper.litres > (workers.bears[1]["pile"] as float), "the hopper holds more ice")
	GameSession.upgrades.host_unlock(&"bear_sledges")
	workers.haulers._process(WorkerHaulers.LOOK_SECONDS)
	workers.path_queue.finish_all()
	workers.haulers._process(0.0)  # the path is planned: off it goes
	var trip: Dictionary = workers.haulers.trip(0)
	check(not trip.is_empty(), "the hauler set out")
	check_eq(trip.get("kind", -1), WorkerHaulers.Kind.DIGGER, "to the stopped digger, not the fuller hopper")
	var before: float = workers.bears[1]["pile"]
	while not workers.haulers.trip(0).is_empty() and (workers.haulers.trip(0)["picked"] as bool) == false:
		workers.haulers._process(0.5)
	check_near(before - (workers.bears[1]["pile"] as float), workers.config.haul_litres * 1.5, 0.01,
		"Hauling Sledges: 50% more out of the digger's pile")


func test_hauler_takes_a_sawn_block_left_on_the_floor_to_the_shop() -> void:
	GameSession.upgrades.host_unlock(&"tool_hand_saw")
	var inventory: InventoryService = GameSession.inventory
	inventory.host_add_ice(1, inventory.get_capacity(), inventory.get_capacity())  # a full pack: the block stays down
	var spot: Vector2 = _clear_spot(1.0)
	var at: Vector3 = Vector3(spot.x, RobotBore.start_y(terrain, spot), spot.y)  # pit space
	GameSession.saws.host_saw_exact(SawCheats.square(at, 0.5), Vector3.DOWN, &"hand_saw")
	check_eq(GameSession.blocks.blocks.size(), 1, "a sawn block lies on the floor")
	workers.request_assign(0, WorkerService.Role.HAULER)
	var money: int = GameSession.economy.get_money()
	workers.haulers._process(WorkerHaulers.LOOK_SECONDS)
	workers.path_queue.finish_all()
	workers.haulers._process(0.0)  # the path is planned: off it goes
	check_eq(workers.haulers.trip(0).get("kind", -1), WorkerHaulers.Kind.LOOSE, "the hauler goes for the block")
	for i: int in 1200:
		if workers.haulers.trip(0).is_empty():
			break
		workers.haulers._process(0.25)
	check_eq(GameSession.blocks.blocks.size(), 0, "it carried the block away")
	check(GameSession.economy.get_money() > money, "and sold it at the bear shop")
