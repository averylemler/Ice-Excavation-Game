extends TestCase
## Bears' paths are searched a little each frame (WorkerPathQueue, BUGS
## B-052): the same path as one long search, without the freeze.

const SPOT: Vector2 = Vector2(41.0, 23.0)

var level: Node3D = null


func before_each() -> void:
	SaveService.save_dir = "user://test_saves"
	SaveService.delete_save()
	level = (load("res://levels/pit_site.tscn") as PackedScene).instantiate() as Node3D
	tree.root.add_child(level)
	await wait_frames(3)
	GameSession.pit.host_start_pit(4242)


func after_each() -> void:
	SaveService.delete_save()
	level.queue_free()
	await wait_frames(2)


func test_a_search_spread_over_frames_finds_the_same_path_in_small_steps() -> void:
	var terrain: PitTerrain = GameSession.ice.block as PitTerrain
	var top: float = terrain.surface_y()
	for i: int in 14:
		terrain.carve(CarveOp.create(Vector3(SPOT.x, top - i * 0.4, SPOT.y), 0.8, 0.2, i, 0.0, 0.0))
	var workers: WorkerService = GameSession.workers
	var from: Vector3 = workers.shop_world()
	var to: Vector3 = terrain.to_global(Vector3(SPOT.x, terrain.floor_height(SPOT.x, SPOT.y, top), SPOT.y))
	var none: Array[Dictionary] = []
	var queue: WorkerPathQueue = WorkerPathQueue.new()
	queue.setup(workers.paths)
	queue.request(&"a", from, to, none)
	queue.request(&"b", to, from, none)
	check(queue.take(&"a").is_empty(), "nothing yet: no search has run")
	var steps: int = 0
	var times: PackedFloat32Array = PackedFloat32Array()
	while queue.finished_count < 2 and steps < 5000:
		var t0: int = Time.get_ticks_usec()
		queue.step(1.5)
		times.append((Time.get_ticks_usec() - t0) / 1000.0)
		steps += 1
	var path: Dictionary = queue.take(&"a")
	check(steps > 4, "spread over many frames (%d)" % steps)
	check(path.get("found", false) as bool, "found the way down the bore")
	check(not queue.is_known(&"a") and queue.is_known(&"b"), "taken once; the other one still waits to be taken")
	var whole: Dictionary = workers.paths.find(from, to, none)
	check_eq(path["points"], whole["points"], "the same path as a search in one go")
	times.sort()
	Log.info(&"debug", "path search: %d steps, median %.1f ms, worst %.1f ms" % [steps, times[times.size() / 2], times[times.size() - 1]])
	check(times[times.size() * 9 / 10] < 6.0, "steps stay short (p90 %.1f ms)" % times[times.size() * 9 / 10])
