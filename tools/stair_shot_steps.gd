extends RefCounted
## Steps for tools/stair_shots.gd: a digger digs an 8 m staircase of ladders
## at a dig mark, then a hauler walks down it.

var tree: SceneTree = null
var _out_dir: String = ""
var _camera: Camera3D = Camera3D.new()


## Takes every shot, then quits.
func run(p_tree: SceneTree, out_dir: String) -> void:
	tree = p_tree
	_out_dir = out_dir
	SaveService.save_dir = "user://screenshot_saves"
	SaveService.delete_save()
	DirAccess.make_dir_recursive_absolute(_out_dir)
	var level: Node3D = (load("res://levels/pit_site.tscn") as PackedScene).instantiate() as Node3D
	tree.root.add_child(level)
	await _frames(10)
	GameSession.pit.host_start_pit(4242)
	var terrain: PitTerrain = GameSession.ice.block as PitTerrain
	terrain.rebuild_all_now()
	await _frames(20)
	var console: CheatConsole = level.get_node("%CheatConsole") as CheatConsole
	console.execute("cold_off")
	console.execute("cave_ins_off")
	console.execute("time noon")
	console.execute("lamp 2")
	level.add_child(_camera)
	_camera.current = true
	_camera.far = 400.0
	for i: int in 2:
		console.execute("bear_hire")
	var workers: WorkerService = GameSession.workers
	var view: WorkerView = (level.get_node("Automation") as PitSiteAutomation).worker_view
	console.execute("bear_mark -10 2")
	workers.request_assign(1, WorkerService.Role.DIGGER)
	var top: float = workers.bears[1]["top"]
	for b: int in 400:
		var dig_y: float = workers.bears[1]["dig_y"]
		if top - dig_y > 8.2:
			break
		workers._apply_dig(1, 1.0e9)  # no hauler yet: it sells its own ice
	workers.request_assign(0, WorkerService.Role.HAULER)
	workers._apply_dig(1, 1.0e9)
	terrain.rebuild_all_now()
	var haulers: WorkerHaulers = workers.haulers
	haulers._process(WorkerHaulers.LOOK_SECONDS)
	workers.path_queue.finish_all()
	haulers._process(0.0)  # the path is planned: off it goes
	var trip: Dictionary = haulers.trip(0)
	if trip.is_empty():
		print("the hauler found no way down")
		tree.quit()
		return
	var path: PackedVector3Array = trip["path"]
	print("hauler path: %d points, %d ladders" % [path.size(), (trip["climbs"] as Array).size()])
	_step(haulers, 0, WorkerHaul.path_seconds(workers.config, path) * 0.8)
	for i: int in 3:
		view._process(0.0)
		await _frames(2)
	var spot: Vector2 = workers.bears[1]["spot"]
	var mouth: Vector3 = terrain.to_global(Vector3(spot.x, top, spot.y))
	var shop: Vector3 = workers.shop_world()
	var toward: Vector3 = ((shop - mouth) * Vector3(1, 0, 1)).normalized()
	_look(mouth + toward * 1.6 + toward.cross(Vector3.UP) * 1.4 + Vector3.UP * 4.5, mouth + Vector3.DOWN * 6.0)
	await _frames(15)
	await _shot("st01_staircase_from_above")
	var body: Node3D = view.bear_body(0)
	_look(mouth + Vector3.UP * 2.2 - toward * 0.3, body.global_position + Vector3.UP * 0.6)
	await _frames(10)
	await _shot("st02_hauler_climbing_down")
	tree.quit()


# Runs bear `index`'s trip `seconds` further on the host (the view follows).
func _step(haulers: WorkerHaulers, index: int, seconds: float) -> void:
	var t: float = 0.0
	while t < seconds:
		var dt: float = minf(0.1, seconds - t)
		var trip: Dictionary = haulers.trips[index]
		trip["t"] = (trip["t"] as float) + dt
		haulers._apply_ladders(index)
		t += dt
	haulers._on_trips_applied(haulers.trips.duplicate(true))


func _look(from: Vector3, at: Vector3) -> void:
	_camera.global_position = from
	_camera.look_at(at, Vector3.UP)


func _frames(n: int) -> void:
	for i: int in n:
		await tree.process_frame


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = tree.root.get_viewport().get_texture().get_image()
	var path: String = _out_dir.path_join(name + ".png")
	img.save_png(path)
	print("saved ", path)
