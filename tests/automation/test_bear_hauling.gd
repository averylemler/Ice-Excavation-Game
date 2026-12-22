extends TestCase
## Hauler bears (BUGS B-028, Avery): a hauler walks to a digger, takes its
## piled ice and sells it at the bear shop (or tips it into the hopper when
## told to, or sends it up the bucket lift from deep in the pit), standing a ladder in a bore too deep to step into. Players mark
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
	workers.haulers.finish_plans()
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
	workers.haulers.finish_plans()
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
	var bore: Vector3 = workers.dig_world(1)
	var before: int = _ladders_near(bore)
	_run_trip()
	check_eq(_ladders_near(bore), before + 1, "a bear ladder in the bore")
	check_eq(machines.player_ladder_count(), 0, "it doesn't use up the players' ladders")
	workers._apply_dig(1, 1.0e9)
	_run_trip()
	check_eq(_ladders_near(bore), before + 1, "the next trip uses the same ladder")


# Ladders standing within 3 m of `spot` (flat). The shop is on the rim, so
# haulers also stand ladders up the pit wall; only the bore's count here.
func _ladders_near(spot: Vector3) -> int:
	var n: int = 0
	for ladder: Dictionary in GameSession.machines.ladders:
		var at: Vector3 = ladder["pos"]
		if Vector2(at.x - spot.x, at.z - spot.z).length() < 3.0:
			n += 1
	return n


func test_hauler_can_bring_ice_to_the_hopper() -> void:
	GameSession.upgrades.host_unlock(&"ice_hopper")
	var hopper: HopperService = GameSession.hopper
	var pit: PitConfig = GameSession.pit.config
	var c: Vector2 = PitOutline.centre(pit)
	var r: float = PitOutline.radius_at(pit, PI) + 4.0
	hopper.host_build(terrain.to_global(Vector3(c.x - r, terrain.surface_y(), c.y)), 0.0)
	check(hopper.placed, "hopper placed")
	workers.request_assign(0, WorkerService.Role.HAULER)
	workers.request_haul_to(0, 1)
	check_eq(workers.haul_hopper(0), 1, "hauler set to the hopper")
	workers.request_assign(1, WorkerService.Role.DIGGER)
	for i: int in 3:
		workers._apply_dig(1, 1.0e9)
	var litres: float = hopper.litres
	_run_trip()
	check(hopper.litres > litres, "the ice went into the hopper")


func test_haulers_leave_robots_and_hoppers_alone() -> void:
	GameSession.upgrades.host_unlock(&"ice_robot")
	GameSession.upgrades.host_unlock(&"ice_hopper")
	var robots: RobotService = GameSession.robots
	var hopper: HopperService = GameSession.hopper
	var pit: PitConfig = GameSession.pit.config
	var c: Vector2 = PitOutline.centre(pit)
	var r: float = PitOutline.radius_at(pit, PI)
	robots.host_build(terrain.to_global(Vector3(c.x - r + 4.0, terrain.surface_y(), c.y)))
	robots.host_dig_now(6)
	check((robots.robots[0]["bin"] as float) > workers.config.min_trip_litres, "the robot's bin has ice")
	hopper.host_build(terrain.to_global(Vector3(c.x - r - 4.0, terrain.surface_y(), c.y)), 0.0)
	hopper.host_add(100.0, 100.0)
	workers.request_assign(0, WorkerService.Role.HAULER)
	workers.haulers._process(WorkerHaulers.LOOK_SECONDS)
	workers.haulers.finish_plans()
	check(workers.haulers.trip(0).is_empty(), "no trip to a robot or a hopper (Avery 2026-12-22)")
	for i: int in 40:
		workers.haulers._process(WorkerHaulers.LOOK_SECONDS)
		workers.haulers.finish_plans()
		hopper._process(WorkerHaulers.LOOK_SECONDS)
	check_near(hopper.litres, 100.0, 0.01, "a hopper with no belt keeps its ice")
	hopper.request_take(hopper.hoppers[0]["id"] as int)
	check(hopper.litres < 100.0 and GameSession.inventory.get_litres(Net.local_peer_id()) > 0.0, "until a player takes it with E")


# BUGS B-047: after selling, haulers jumped to their waiting spot, and back
# to the counter for the next trip.
func test_hauler_never_jumps_between_trips() -> void:
	workers.request_assign(0, WorkerService.Role.HAULER)
	workers.request_assign(1, WorkerService.Role.DIGGER)
	for i: int in 3:
		workers._apply_dig(1, 1.0e9)
	var view: WorkerView = (level.get_node("Automation") as PitSiteAutomation).worker_view
	var body: Node3D = view.bear_body(0)
	view.set_process(false)
	workers.haulers.set_process(false)
	workers.set_process(false)
	view._process(0.0)
	var last: Vector3 = body.global_position
	var worst: float = 0.0
	var rested: float = 0.0
	var trips: int = 0
	var was_out: bool = false
	for i: int in 6000:
		workers.path_queue.step(workers.config.path_ms_per_frame)  # its way is searched while it strolls
		workers.haulers._process(0.05)
		view._process(0.05)
		worst = maxf(worst, body.global_position.distance_to(last))
		last = body.global_position
		var out: bool = not workers.haulers.trip(0).is_empty()
		if was_out and not out:
			trips += 1
		was_out = out
		if out:
			rested = 0.0
		else:
			rested += 0.05
			if rested > 3.0:  # long enough to stroll to its spot: more ice, another trip
				if trips >= 2:
					break
				rested = 0.0
				for k: int in 3:
					workers._apply_dig(1, 1.0e9)
	check(trips >= 2, "%d trips" % trips)
	check(worst <= workers.config.walk_speed * 0.05 * 1.6, "it only ever walks (biggest step in 0.05 s: %.2f m)" % worst)
	var spot: Vector3 = workers.haulers.rest(0)["to"]
	check(last.distance_to(spot) < 0.05, "and ends at its waiting spot")


func test_hauler_sends_deep_ice_up_the_bucket_lift() -> void:
	GameSession.upgrades.host_unlock(&"bucket_lift")
	var machines: MachineService = GameSession.machines
	check_near(machines.lift_world.y, 0.0, 0.01, "the crane stands on the ice (BUGS B-048)")
	var rope: Vector3 = terrain.to_local(machines.lift_world)
	# An open hole 5 m deep under the rope, with the digger's ice at its far side.
	for x: int in 5:
		for y: int in 6:
			var hole: CarveOp = CarveOp.create(Vector3(rope.x + x * 1.0, rope.y - y * 0.8, rope.z), 1.2, 0.0, 0, 0.0, 0.0)
			hole.tier = CarveOp.ROBOT_TIER
			GameSession.ice.host_machine_carve(hole)
	check(machines.bucket_depth > 4.0, "the bucket hangs %.1f m down" % machines.bucket_depth)
	workers.request_assign(0, WorkerService.Role.HAULER)
	workers.request_assign(1, WorkerService.Role.DIGGER)
	var list: Array[Dictionary] = workers.bears.duplicate(true)
	list[1]["marked"] = true
	list[1]["spot"] = Vector2(rope.x + 4.0, rope.z)
	list[1]["dig_y"] = terrain.floor_height(rope.x + 4.0, rope.z, terrain.surface_y())
	list[1]["top"] = list[1]["dig_y"]
	list[1]["pile"] = 200.0
	list[1]["pile_value"] = 200.0
	workers._set_bears(list)
	workers.diggers.host_drop(1)
	workers.set_process(false)
	workers.haulers.set_process(false)
	machines.set_process(false)
	var money: int = GameSession.economy.get_money()
	workers.haulers._process(WorkerHaulers.LOOK_SECONDS)
	workers.haulers.finish_plans()
	check(workers.haulers.trip(0).get("lift", false) as bool, "it plans to use the lift")
	var t: float = 0.0
	while machines.bucket_phase == MachineService.Phase.BOTTOM and t < 120.0:
		workers.haulers._process(0.1)
		t += 0.1
	check_near(machines.bucket_litres, workers.config.haul_litres, 0.01, "its load rides up in the bucket")
	check(workers.haulers.trip(0).is_empty(), "the trip is over: it stays down there")
	var start: Vector3 = workers.haulers.rest(0)["to"]
	check(start.y < -workers.config.lift_min_depth, "resting beside the bucket, %.1f m down" % -start.y)
	check_eq(GameSession.economy.get_money(), money, "not sold before it reaches the top")
	# The next load waits for the bucket to come back.
	workers.haulers._process(WorkerHaulers.LOOK_SECONDS)
	workers.haulers.finish_plans()
	var out: PackedVector3Array = workers.haulers.trip(0)["out"]["path"]
	check(out[0].distance_to(start) < 0.05, "the next trip starts where it stands")
	for i: int in 200:
		workers.haulers._process(0.1)
	check(workers.haulers.trip(0).get("picked", false) as bool, "it waits with its load while the bucket is away")
	for i: int in 40:
		machines._process(0.5)
	check(GameSession.economy.get_money() > money, "the lift sold the first load at the top")
	workers.haulers._process(0.1)
	check_near(machines.bucket_litres, workers.config.haul_litres, 0.01, "and the second load goes up")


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
