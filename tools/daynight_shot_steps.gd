extends RefCounted
## Steps for tools/daynight_shots.gd: the same view from the camp at noon,
## at dusk, at night and at dawn, then a hole dug at night with a headlamp.

var tree: SceneTree = null
var _out_dir: String = ""
var _player: PlayerController = null
var _terrain: PitTerrain = null


## Starts a pit, takes the shots, then quits.
func run(p_tree: SceneTree, out_dir: String) -> void:
	tree = p_tree
	_out_dir = out_dir
	SaveService.save_dir = "user://daynight_shot_saves"
	SaveService.delete_save()
	DirAccess.make_dir_recursive_absolute(_out_dir)
	var level: Node3D = (load("res://levels/pit_site.tscn") as PackedScene).instantiate() as Node3D
	tree.root.add_child(level)
	await _frames(10)
	GameSession.pit.host_start_pit(4242)
	_terrain = GameSession.ice.block as PitTerrain
	var cfg: PitConfig = _terrain.config
	var sy: float = _terrain.surface_y()
	_terrain.rebuild_all_now()
	await _frames(60)
	_player = (level.get_node("%PlayerSpawner") as PlayerSpawner).get_local_player()
	_player.set_physics_process(false)
	_player.set_process(false)
	var clock: DayNightService = GameSession.day_night
	clock.request_set_speed(0.0)
	var c: Vector2 = cfg.camp_center
	var from: Vector3 = Vector3(c.x - 3.0, sy + 2.6, c.y + 6.0)
	var at: Vector3 = Vector3(c.x + 14.0, sy - 1.0, c.y - 8.0)
	var times: Dictionary = {"d1_noon": 360.0, "d2_dusk": 700.0, "d3_night": 1080.0, "d4_dawn": 1435.0}
	for shot: String in times:
		var t: float = times[shot]
		clock.request_set_time(t)
		await _view(from, at, shot)
	# A hole beside the camp, at night, with the Headlamp.
	var hole: Vector2 = c + Vector2(9.0, -2.0)
	var seed: int = 910000
	var yy: float = sy
	while yy > sy - 3.0:
		for dx: float in [-1.0, -0.5, 0.0, 0.5, 1.0]:
			for dz: float in [-1.0, -0.5, 0.0, 0.5, 1.0]:
				GameSession.ice.host_carve_exact(CarveOp.create(Vector3(hole.x + dx, yy, hole.y + dz), 0.45, 0.3, seed))
				seed += 1
		yy -= 0.3
	_terrain.rebuild_all_now()
	await _frames(60)
	var lamp: Headlamp = _player.camera.get_node_or_null(^"Headlamp") as Headlamp
	if lamp != null:
		lamp.forced_level = 1
	clock.request_set_time(1080.0)
	await _view(Vector3(hole.x - 2.6, sy + 1.7, hole.y + 2.6), Vector3(hole.x, sy - 2.5, hole.y), "d5_night_dig_headlamp")
	tree.quit()


func _view(from: Vector3, at: Vector3, name: String) -> void:
	_player.global_position = _terrain.to_global(from) - (_player.camera.global_position - _player.global_position)
	_player.camera.look_at(_terrain.to_global(at))
	await _frames(30)
	await RenderingServer.frame_post_draw
	var path: String = _out_dir.path_join(name + ".png")
	tree.root.get_viewport().get_texture().get_image().save_png(path)
	print("saved ", path)


func _frames(n: int) -> void:
	for i: int in n:
		await tree.process_frame
