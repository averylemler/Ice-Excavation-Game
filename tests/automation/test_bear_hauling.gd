extends TestCase
## Hauler bears (BUGS B-028, Avery): a hauler walks to a digger, takes its
## piled ice and sells it at the bear shop (or tips it into the hopper when
## told to), standing a ladder in a bore too deep to step into. Players mark
## where diggers start (right-click the ice). Diggers stand a support beam
## where their bore opens under a deep ice roof.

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


# Runs hauler 0's trip on the host until it ends. Returns the seconds it took.
func _run_trip() -> float:
	var t: float = 0.0
	workers.haulers._process(WorkerHaulers.LOOK_SECONDS)
	check(not workers.haulers.trip(0).is_empty(), "the hauler set out")
	while not workers.haulers.trip(0).is_empty() and t < 300.0:
		workers.haulers._process(0.25)
		t += 0.25
	return t


func _pile(index: int) -> float:
	var pile: float = workers.bears[index]["pile"]
	return pile


func test_hauler_carries_the_diggers_ice_to_the_bear_shop() -> void:
	workers.request_assign(0, WorkerService.Role.HAULER)
	workers.request_assign(1, WorkerService.Role.DIGGER)
	var money: int = GameSession.economy.get_money()
	for i: int in 4:
		workers._apply_dig(1, 1.0e9)
	check(_pile(1) > workers.config.min_trip_litres, "the digger piles its ice for the hauler (%.0f L)" % _pile(1))
	check_eq(GameSession.economy.get_money(), money, "nothing sold until the hauler brings it")
	var before: float = _pile(1)
	var seconds: float = _run_trip()
	check(seconds > 2.0, "the trip takes time: the bear walks (%.1f s)" % seconds)
	check_near(before - _pile(1), minf(before, workers.config.haul_litres), 0.01, "picked up a load")
	check(GameSession.economy.get_money() > money, "and sold it at the bear shop")


func test_hauler_walks_instead_of_standing_still() -> void:
	workers.request_assign(0, WorkerService.Role.HAULER)
	workers.request_assign(1, WorkerService.Role.DIGGER)
	for i: int in 3:
		workers._apply_dig(1, 1.0e9)
	workers.haulers._process(WorkerHaulers.LOOK_SECONDS)
	var view: WorkerView = (level.get_node("Automation") as PitSiteAutomation).worker_view
	var body: Node3D = view.bear_body(0)
	var start: Vector3 = body.global_position
	for i: int in 20:
		view._process(0.1)
	check(body.global_position.distance_to(start) > 1.0, "the hauler moved %.1f m in 2 s" % body.global_position.distance_to(start))


func test_hauler_stands_a_ladder_in_a_deep_bore() -> void:
	workers.request_assign(1, WorkerService.Role.DIGGER)
	for i: int in 12:
		workers._apply_dig(1, 1.0e9)  # no hauler yet: it sells its own ice
	workers.request_assign(0, WorkerService.Role.HAULER)
	workers._apply_dig(1, 1.0e9)
	var machines: MachineService = GameSession.machines
	var before: int = machines.ladders.size()
	_run_trip()
	check_eq(machines.ladders.size(), before + 1, "a bear ladder in the bore")
	check_eq(machines.player_ladder_count(), 0, "it doesn't use up the players' ladders")
	workers._apply_dig(1, 1.0e9)
	_run_trip()
	check_eq(machines.ladders.size(), before + 1, "the next trip uses the same ladder")


func test_hauler_can_bring_ice_to_the_hopper() -> void:
	GameSession.upgrades.host_unlock(&"ice_hopper")
	var hopper: HopperService = GameSession.hopper
	var pit: PitConfig = GameSession.pit.config
	var c: Vector2 = PitOutline.centre(pit)
	var r: float = PitOutline.radius_at(pit, PI) + 4.0
	hopper.request_place(terrain.to_global(Vector3(c.x - r, terrain.surface_y(), c.y)), 0.0)
	check(hopper.placed, "hopper placed")
	workers.request_assign(0, WorkerService.Role.HAULER)
	workers.request_haul_to(0, true)
	var to_hopper: bool = workers.bears[0]["to_hopper"]
	check(to_hopper, "hauler set to the hopper")
	workers.request_assign(1, WorkerService.Role.DIGGER)
	for i: int in 3:
		workers._apply_dig(1, 1.0e9)
	var litres: float = hopper.litres
	_run_trip()
	check(hopper.litres > litres, "the ice went into the hopper")


func test_hauler_fetches_from_an_ice_robot() -> void:
	GameSession.upgrades.host_unlock(&"ice_robot")
	var robots: RobotService = GameSession.robots
	var pit: PitConfig = GameSession.pit.config
	var c: Vector2 = PitOutline.centre(pit)
	var r: float = PitOutline.radius_at(pit, PI) - 4.0
	robots.request_place(terrain.to_global(Vector3(c.x - r, terrain.surface_y(), c.y)))
	robots.host_dig_now(6)
	var bin: float = robots.robots[0]["bin"]
	check(bin > workers.config.min_trip_litres, "the robot's bin has ice (%.0f L)" % bin)
	workers.request_assign(0, WorkerService.Role.HAULER)
	var money: int = GameSession.economy.get_money()
	_run_trip()
	var after: float = robots.robots[0]["bin"]
	check_near(bin - after, minf(bin, workers.config.haul_litres), 0.01, "hauler took ice from the robot's bin")
	check(GameSession.economy.get_money() > money, "and sold it at the bear shop")


func test_digger_starts_where_the_player_marked() -> void:
	var pit: PitConfig = GameSession.pit.config
	var c: Vector2 = PitOutline.centre(pit)
	var r: float = PitOutline.radius_at(pit, PI) - 4.0
	var spot: Vector2 = c + Vector2(-r, 0.0)
	var point: Vector3 = terrain.to_global(Vector3(spot.x, RobotBore.start_y(terrain, spot), spot.y))
	workers.marks.request_mark(point)
	check_eq(workers.marks.count(), 1, "marked")
	workers.request_assign(1, WorkerService.Role.DIGGER)
	var at: Vector2 = workers.bears[1]["spot"]
	check(at.distance_to(spot) < 0.05, "the digger took the mark")
	check_eq(workers.marks.count(), 0, "mark used")
	var second: Vector2 = c + Vector2(-r, 4.0)
	workers.marks.request_mark(terrain.to_global(Vector3(second.x, RobotBore.start_y(terrain, second), second.y)))
	check_eq(workers.marks.count(), 1, "a second mark waits (the digger is on a mark)")
	workers.marks.request_mark(terrain.to_global(Vector3(second.x + 0.5, 0.0, second.y)))
	check_eq(workers.marks.count(), 0, "right-click near a mark takes it away")
	var sections: Dictionary = SaveService.build_save_data()["sections"]
	var saved: Dictionary = sections["workers"]
	check(saved.has("marks"), "marks are saved")


func test_digger_stands_a_beam_under_an_ice_roof() -> void:
	var pit: PitConfig = GameSession.pit.config
	var c: Vector2 = PitOutline.centre(pit)
	var floor_y: float = terrain.surface_y() - 9.0
	var spot: Vector2 = Vector2.INF
	for i: int in 16:  # a spot clear of buried finds
		var angle: float = PI * 0.5 + i * 0.35
		var try: Vector2 = c + Vector2(cos(angle), sin(angle)) * (PitOutline.radius_at(pit, angle) - 4.0)
		if not pit.camp_rect().grow(2.0).has_point(try) \
				and not GameSession.cave_ins._near_find(terrain.to_global(Vector3(try.x, floor_y, try.y))):
			spot = try
			break
	check(spot != Vector2.INF, "found a spot clear of finds")
	# A small cave 9 m down: floor at floor_y, roof about 2.5 m above it.
	var cave: CarveOp = CarveOp.create(Vector3(spot.x, floor_y + 1.4, spot.y), 1.6, 0.0, 0, 0.0, 0.0)
	cave.tier = CarveOp.ROBOT_TIER
	GameSession.ice.host_machine_carve(cave)
	var floor_at: float = floor_y + 0.1
	while terrain.sample(Vector3(spot.x, floor_at, spot.y)) < 0.0 and floor_at < floor_y + 2.0:
		floor_at += terrain.cell_size() * 0.5
	var mouth: Vector3 = terrain.to_global(Vector3(spot.x, floor_at, spot.y))
	check(GameSession.cave_ins.at_risk(mouth), "the cave floor is at risk of a cave-in")
	workers.marks.request_mark(mouth)
	workers.request_assign(1, WorkerService.Role.DIGGER)
	workers._apply_dig(1, 1.0e9)
	var beam: bool = workers.bears[1]["beam"]
	check(beam, "the digger stood a support beam")
	check(GameSession.cave_ins.is_braced(mouth), "its bore is braced")
	check_eq(GameSession.cave_ins.player_beam_count(), 0, "not one of the players' beams")


func test_hauler_walks_around_a_deep_trench() -> void:
	# Avery: "add pathfinding for the worker bears". A trench dug across the
	# straight line from the bear shop to a bore: the bear walks around it.
	var pit: PitConfig = GameSession.pit.config
	var shop: Vector3 = workers.shop_world()
	var away: Vector2 = Vector2(-1.0, 0.0)  # the deck stands in the middle of the pit
	var far: Vector2 = pit.camp_center + away * PitOutline.radius_at(pit, away.angle()) * 0.7
	var goal: Vector3 = terrain.to_global(Vector3(far.x, RobotBore.start_y(terrain, far), far.y))
	var finder: WorkerPath = WorkerPath.new(terrain, pit, workers.config)
	var before: PackedVector3Array = finder.find(shop, goal, 0.5, shop.y)
	check(before.size() >= 2, "a route on open ice")
	check(WorkerPath.length(before) < Vector2(goal.x - shop.x, goal.z - shop.z).length() * 1.15, "nearly straight on open ice")
	# The trench: 7 m long, 1.4 m wide, 4 m deep, across the line 3.5 m
	# before the bore.
	var mid: Vector3 = terrain.to_local(goal.move_toward(shop, 3.5))
	check(not pit.camp_rect().grow(1.0).has_point(Vector2(mid.x, mid.z)), "the trench is off the deck (%s, deck %s)" % [mid, pit.camp_rect()])
	var along: Vector2 = Vector2(goal.x - shop.x, goal.z - shop.z).normalized()
	var across: Vector2 = along.orthogonal()
	var top: float = terrain.surface_y() + 1.0
	var size: Vector3 = Vector3(0.7, 2.0, 3.5)  # half sizes: along, up, across
	var middle: Vector3 = Vector3(mid.x, top - size.y, mid.z)
	terrain.volume.subtract_shape(middle, 4.5, func(p: Vector3) -> float:
		var d: Vector2 = Vector2(p.x - middle.x, p.z - middle.z)
		var q: Vector3 = Vector3(absf(d.dot(along)), absf(p.y - middle.y), absf(d.dot(across))) - size
		return q.max(Vector3.ZERO).length() + minf(maxf(q.x, maxf(q.y, q.z)), 0.0))
	var route: PackedVector3Array = finder.find(shop, goal, 0.5, shop.y)
	check(route.size() >= 3, "the route turns (%d points)" % route.size())
	check(WorkerPath.length(route) > WorkerPath.length(before) + 0.5, "and is longer than the straight line")
	var length: float = WorkerPath.length(route)
	var crossed: bool = false
	var d: float = 0.0
	while d < length:
		var p: Vector3 = terrain.to_local(WorkerPath.point_at(route, d))
		var off: Vector2 = Vector2(p.x - middle.x, p.z - middle.z)
		if absf(off.dot(along)) < size.x - 0.1 and absf(off.dot(across)) < size.z - 0.1:
			crossed = true
		d += 0.1
	check(not crossed, "the bear never walks over the trench")
	check_eq(route[0], shop, "from the shop")
	check_eq(route[route.size() - 1], goal, "to the bore")


func test_hauler_trip_follows_its_route() -> void:
	workers.request_assign(0, WorkerService.Role.HAULER)
	workers.request_assign(1, WorkerService.Role.DIGGER)
	for i: int in 3:
		workers._apply_dig(1, 1.0e9)
	workers.haulers._process(WorkerHaulers.LOOK_SECONDS)
	var trip: Dictionary = workers.haulers.trip(0)
	var path: PackedVector3Array = trip["path"]
	var shop: Vector3 = trip["shop"]
	check(path.size() >= 2, "the trip carries its route")
	check_near(WorkerHaul.walk_seconds(workers.config, shop, trip), WorkerPath.length(path) / workers.config.walk_speed,
			0.001, "walking time follows the route")
	var halfway: float = WorkerPath.length(path) * 0.5 / workers.config.walk_speed
	check(WorkerHaul.position_at(workers.config, shop, trip, halfway).distance_to(WorkerPath.point_at(path, WorkerPath.length(path) * 0.5)) < 0.01,
			"halfway out the bear is halfway along the route")
