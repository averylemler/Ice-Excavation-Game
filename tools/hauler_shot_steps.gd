extends RefCounted
## Steps for tools/hauler_shots.gd.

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
	level.add_child(_camera)
	_camera.current = true
	_camera.far = 400.0
	for i: int in 3:
		console.execute("bear_hire")
	var workers: WorkerService = GameSession.workers
	var view: WorkerView = (level.get_node("Automation") as PitSiteAutomation).worker_view
	console.execute("bear_mark -10 2")
	workers.request_assign(1, WorkerService.Role.DIGGER)
	for b: int in 14:
		workers._apply_dig(1, 1.0e9)  # no hauler yet: a deep bore
	workers.request_assign(0, WorkerService.Role.HAULER)
	workers.request_assign(2, WorkerService.Role.HAULER)
	workers._apply_dig(1, 1.0e9)
	workers._apply_dig(1, 1.0e9)
	console.execute("bear_mark -9 -6")
	terrain.rebuild_all_now()
	var haulers: WorkerHaulers = workers.haulers
	# Hauler 1 halfway down the ladder.
	haulers._process(WorkerHaulers.LOOK_SECONDS)
	var trip: Dictionary = haulers.trip(0)
	var shop: Vector3 = trip["shop"]
	var top: Vector3 = trip["top"]
	var bottom: Vector3 = trip["bottom"]
	var walk: float = WorkerHaul.walk_seconds(workers.config, shop, trip)
	var climb: float = WorkerHaul.climb_seconds(workers.config, top, bottom)
	_step(haulers, 0, walk + 0.1)
	await _frames(3)
	_step(haulers, 0, climb * 0.5)
	haulers._process(WorkerHaulers.LOOK_SECONDS)  # hauler 2 sets out
	_step(haulers, 2, walk * 0.5)
	for i: int in 3:
		view._process(0.0)
		await _frames(2)
	var hole: Vector3 = workers.dig_world(1)
	var toward: Vector3 = (shop - hole) * Vector3(1, 0, 1)
	toward = toward.normalized()
	var mouth: Vector3 = Vector3(hole.x, top.y, hole.z)
	_look(mouth - toward * 2.2 + toward.cross(Vector3.UP) * 1.2 + Vector3.UP * 2.4, bottom + Vector3.UP * 1.2)
	await _frames(15)
	await _shot("h01_hauler_climbs_down_to_digger")
	_look(mouth - toward * 7.0 + Vector3.UP * 5.0, (mouth + shop) * 0.5)
	await _frames(10)
	await _shot("h02_haulers_walking_and_dig_mark")
	# Hauler 1 carrying ice back to the bear shop.
	_step(haulers, 0, climb * 0.5 + workers.config.pickup_seconds + climb + walk * 0.6)
	for i: int in 3:
		view._process(0.0)
		await _frames(2)
	var body: Node3D = view.bear_body(0)
	_look(body.global_position - toward * 3.0 + toward.cross(Vector3.UP) * 2.5 + Vector3.UP * 1.8, body.global_position + Vector3.UP * 0.9)
	await _frames(10)
	await _shot("h03_hauler_brings_ice_to_shop")
	var menu: BearRoster = (level.get_node("Automation") as PitSiteAutomation).roster
	menu.open(0)
	await _frames(5)
	await _shot("h04_bear_list_ice_to_switch")
	tree.quit()


# Runs bear `index`'s trip `seconds` further on the host (the view follows).
func _step(haulers: WorkerHaulers, index: int, seconds: float) -> void:
	var t: float = 0.0
	while t < seconds:
		var dt: float = minf(0.1, seconds - t)
		var trip: Dictionary = haulers.trips[index]
		trip["t"] = (trip["t"] as float) + dt
		t += dt
	haulers._process(0.0)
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
