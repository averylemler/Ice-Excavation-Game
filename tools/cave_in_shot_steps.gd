extends RefCounted
## Steps for tools/cave_in_shots.gd: a cave-in seen by the player under it,
## from the first crack to the game-over card, and Bearville's lampposts and
## posters early on, finished and at night.

var tree: SceneTree = null
var _out_dir: String = ""
var _level: Node3D = null
var _player: PlayerController = null
var _console: CheatConsole = null


## Takes the shots of `part` ("cave" or "town"), then quits.
func run(p_tree: SceneTree, out_dir: String, part: String) -> void:
	tree = p_tree
	_out_dir = out_dir
	SaveService.save_dir = "user://cave_in_shot_saves_" + part
	SaveService.delete_save()
	DirAccess.make_dir_recursive_absolute(_out_dir)
	tree.root.disable_3d = true  # only the shots are drawn: a software renderer takes seconds per frame
	PitLaunch.new_pit_size = 0
	_level = (load("res://levels/pit_site.tscn") as PackedScene).instantiate() as Node3D
	tree.root.add_child(_level)
	await _frames(10)
	(GameSession.ice.block as PitTerrain).rebuild_all_now()
	await _frames(40)
	_player = (_level.get_node("%PlayerSpawner") as PlayerSpawner).get_local_player()
	_console = _level.get_node("%CheatConsole") as CheatConsole
	if part == "town":
		await _town()
	else:
		await _cave()
	tree.paused = false
	tree.quit()


func _cave() -> void:
	var service: CaveInService = GameSession.cave_ins
	_console.execute("unlock_upgrade support_beams")
	_console.execute("cave_ins_off")
	for i: int in GameSession.caves.caves.size():
		_console.execute("cave_goto %d" % i)
		await _frames(3)
		if i >= 1 and service.at_risk(_player.global_position):
			break
	await _frames(20)
	(_level.get_node("Hazards") as PitSiteHazards).cold.set_warmth(45.0)
	_player.head.rotation.x = 0.35
	await _shot("c0_before")
	service.host_start_cave_in(Net.local_peer_id(), _player.global_position)
	await _seconds(service.config.warning_seconds * 0.35)
	await _shot("c1_cracks")
	await _seconds(service.config.warning_seconds * 0.45)
	await _shot("c2_about_to_fall")
	await service.falling
	for i: int in 4:
		await _seconds(service.config.fall_seconds * 0.24)
		await _shot("c3_falling_%d" % i)
	await service.collapsed
	await _seconds(service.config.buried_seconds * 0.6)
	await _shot("c4_buried")
	await service.caught
	await tree.create_timer(0.8).timeout
	await _shot("c5_dark")
	await tree.create_timer(2.0).timeout
	await _shot("c6_game_over")


func _town() -> void:
	var camera: Camera3D = Camera3D.new()
	_level.add_child(camera)
	camera.current = true
	camera.fov = 65.0
	for ui: Node in _level.find_children("*", "CanvasLayer", true, false):
		(ui as CanvasLayer).visible = false
	var view: VillageView = (_level.get_node("Village") as VillageSite).view
	var town: Node3D = view.looks_anchor
	_console.execute("unlock_upgrade recruiting_posters")
	await _look(camera, view.layout().village_pole_top() * 0.93 - Vector3.UP * 1.2, view.layout().village_pole_top() - Vector3.UP * 2.2, "t0_pole_poster")
	_console.execute("unlock_all_upgrades")
	_console.execute("village_build 8 2")
	view.finish_all()
	await _look(camera, town.to_global(Vector3(0.0, 14.0, 24.0)), town.global_position, "t1_small_town")
	_console.execute("village_build 41 6")
	view.finish_all()
	await _look(camera, town.to_global(Vector3(0.0, 24.0, 32.0)), town.to_global(Vector3(0.0, 0.0, -3.0)), "t2_finished_town")
	await _look(camera, town.to_global(Vector3(0.1, 52.0, 0.0)), town.global_position, "t3_from_above")
	await _look(camera, town.to_global(Vector3(1.4, 1.8, -3.9)), town.to_global(Vector3(-0.1, 1.1, -7.2)), "t4_lodge_posters")
	await _look(camera, town.to_global(Vector3(-1.0, 1.7, 12.0)), town.to_global(Vector3(0.0, 1.6, 0.0)), "t5_street")
	GameSession.day_night.request_set_time(GameSession.day_night.config.day_seconds + 120.0)
	await _frames(20)
	await _look(camera, town.to_global(Vector3(0.0, 24.0, 32.0)), town.to_global(Vector3(0.0, 0.0, -3.0)), "t6_night")


func _look(camera: Camera3D, from: Vector3, at: Vector3, name: String) -> void:
	camera.global_position = from
	camera.look_at(at)
	await _frames(6)
	await _shot(name)


func _seconds(seconds: float) -> void:
	await tree.create_timer(seconds).timeout  # game time: follows Engine.time_scale


func _frames(n: int) -> void:
	for i: int in n:
		await tree.process_frame


func _shot(name: String) -> void:
	Engine.time_scale = 0.0  # the game waits while this frame is drawn
	tree.root.disable_3d = false
	await _frames(3)
	await RenderingServer.frame_post_draw
	var path: String = _out_dir.path_join(name + ".png")
	tree.root.get_viewport().get_texture().get_image().save_png(path)
	print("saved ", path)
	tree.root.disable_3d = true
	await _frames(2)
	Engine.time_scale = 1.0
