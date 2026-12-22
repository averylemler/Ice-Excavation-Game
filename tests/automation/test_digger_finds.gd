extends TestCase
## Digger bears and finds (Avery): a digger walks to the nearest find, digs
## around it but leaves a block of ice on it, stands ladders on the way, runs
## to camp and waves; E on it (request_guide) walks the player to the find,
## and once the find is dug out it goes on to the next. Worker bears find
## their way with WorkerPaths. Operators face their machine (BUGS B-030).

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


func after_each() -> void:
	SaveService.delete_save()
	level.queue_free()
	await wait_frames(2)


func _phase() -> int:
	var now: Dictionary = workers.diggers.job(0)
	return now["phase"] if not now.is_empty() else -1


# Ticks digger 0 on the host until it reaches `phase` (or gives up).
func _run_until(phase: int) -> void:
	for i: int in 4000:
		if _phase() == phase:
			return
		workers.diggers.host_tick(0, 1.0e6)
		workers.path_queue.finish_all()


func test_digger_digs_around_the_nearest_find_and_waves_at_camp() -> void:
	workers.request_assign(0, WorkerService.Role.DIGGER)
	var camp: Vector3 = workers.diggers.camp_spot(0)
	var nearest: int = WorkerFinds.nearest(GameSession.specimen, terrain, GameSession.pit.config, workers.config.dig,
		camp, [] as Array[int])
	check(nearest >= 0, "there is a find to dig toward")
	workers.diggers.host_tick(0, 0.0)
	var now: Dictionary = workers.diggers.job(0)
	check_eq(now["find"], nearest, "the digger took the nearest find")
	check_eq(_phase(), WorkerDiggers.Phase.MOVE, "and walks there first")
	var money: int = GameSession.economy.get_money()
	var condition: float = GameSession.specimen.condition_of(nearest)
	_run_until(WorkerDiggers.Phase.REPORT)
	var report: Dictionary = workers.diggers.job(0)["walk"]
	var shaft: Dictionary = (workers.diggers.job(0)["plan"] as Array)[0]
	var depth: float = (shaft["from"] as float) - (shaft["to"] as float)
	var climbs: int = (report["climbs"] as Array).size()
	check(climbs > 0 if depth > workers.config.path_max_step else climbs == 0,
		"a ladder out of the shaft only if it is too deep to step out of (%.1f m, %d ladders)" % [depth, climbs])
	_run_until(WorkerDiggers.Phase.WAVE)
	check_eq(_phase(), WorkerDiggers.Phase.WAVE, "dug around it and waves at camp")
	check(GameSession.economy.get_money() > money, "its ice was sold (no hauler)")
	check(not GameSession.specimen.is_freed(nearest), "the find is still in its block of ice for the player")
	check_near(GameSession.specimen.condition_of(nearest), condition, 0.001, "and not chipped")
	check_eq(GameSession.machines.ladders.size(), climbs, "it stood the ladders on its way")
	check_eq(GameSession.machines.player_ladder_count(), 0, "not one of the players' ladders")
	var spot: Vector3 = workers.diggers.work_world(0)
	check(spot.distance_to(camp) < 0.01, "it waits at camp")


func test_e_on_the_waving_digger_leads_the_way_then_it_digs_the_next_find() -> void:
	workers.request_assign(0, WorkerService.Role.DIGGER)
	_run_until(WorkerDiggers.Phase.WAVE)
	var first: int = workers.diggers.job(0)["find"]
	workers.diggers.request_guide(0)
	check_eq(_phase(), WorkerDiggers.Phase.GUIDE, "E: the bear shows the way")
	workers.diggers.host_tick(0, 0.0)  # asks for its path
	workers.path_queue.finish_all()
	workers.diggers.host_tick(0, 0.0)
	var walk: Dictionary = workers.diggers.job(0)["walk"]
	var path: PackedVector3Array = walk["path"]
	check(path.size() >= 2, "along a path")
	_run_until(WorkerDiggers.Phase.WAIT)
	check_eq(_phase(), WorkerDiggers.Phase.WAIT, "and waits by the find")
	workers.diggers.host_tick(0, 1.0)
	check_eq(workers.diggers.job(0)["find"], first, "still the same find until it is dug out")
	GameSession.specimen._on_state_applied(first, 1.0, true, 0)  # the player chipped it free
	workers.diggers.host_tick(0, 0.0)
	var next: Dictionary = workers.diggers.job(0)
	check(not next.is_empty() and (next["find"] as int) != first, "on to the next closest find")


func test_paths_climb_a_ladder_where_a_step_is_too_tall() -> void:
	var pit: PitConfig = GameSession.pit.config
	var c: Vector2 = PitOutline.centre(pit)
	var r: float = PitOutline.radius_at(pit, PI) - 4.0
	var spot: Vector2 = c + Vector2(-r, 0.0)
	var top_y: float = RobotBore.start_y(terrain, spot)
	var flat: Dictionary = workers.paths.find(terrain.to_global(Vector3(spot.x + 10.0, top_y, spot.y)), terrain.to_global(Vector3(spot.x, top_y, spot.y)), [] as Array[Dictionary])
	var flat_points: PackedVector3Array = flat["points"]
	check(flat_points.size() <= 5, "over easy ground the route is pulled straight (%d points)" % flat_points.size())
	for i: int in 12:  # a 3 m deep bore
		GameSession.ice.host_machine_carve(RobotBore.bite_op(workers.config.dig, spot, top_y - i * workers.config.dig.bite_depth))
	var bottom: Vector3 = terrain.to_global(Vector3(spot.x, RobotBore.start_y(terrain, spot), spot.y))
	# From the ice beside the bore (the shop is up on the rim, past the pit wall).
	var from: Vector3 = terrain.to_global(Vector3(spot.x + 10.0, top_y, spot.y))
	var found: Dictionary = workers.paths.find(from, bottom, [] as Array[Dictionary])
	var points: PackedVector3Array = found["points"]
	var climbs: Array = found["climbs"]
	check(points.size() >= 4, "down and up a ladder, not a straight line (%d points)" % points.size())
	check_eq(climbs.size(), 1, "one ladder down into the bore")
	var height: float = climbs[0]["height"]
	check(height > workers.config.path_max_step, "a ladder only where the step is too tall (%.1f m)" % height)
	check(points[points.size() - 1].distance_to(bottom) < 0.01, "ends at the bottom of the bore")


func test_operator_faces_the_compactor() -> void:
	var conveyor: ConveyorService = GameSession.conveyor
	var at: Vector3 = workers.shop_world() + Vector3(-6.0, 0.0, 3.0)
	GameSession.upgrades.host_unlock(&"conveyor_line")
	conveyor.host_build_compactor(at, 0.0)
	workers.request_assign(0, WorkerService.Role.OPERATOR)
	var view: WorkerView = (level.get_node("Automation") as PitSiteAutomation).worker_view
	view._refresh()
	var body: Node3D = view.bear_body(0)
	var bear: PolarBear = body.get_child(1) as PolarBear
	var forward: Vector3 = Vector3(sin(bear.rotation.y), 0.0, cos(bear.rotation.y))
	var to_machine: Vector3 = (conveyor.compactor_pos - body.global_position) * Vector3(1, 0, 1)
	check(forward.dot(to_machine.normalized()) > 0.9, "the operator bear looks at the machine it runs")
