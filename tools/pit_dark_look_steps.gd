extends RefCounted
## Steps for tools/pit_dark_look.gd: a fresh pit seen from the surface, then a
## 12 m shaft seen from its top and from 8 m down, each without and with the
## headlamp upgrades. Pass "quick" after the prefix for the surface shot only, "shaft" for
## the shots from down the shaft only, "dug" for the shallow digging only
## ("nodug" too: without the dug map, for a before shot).

var tree: SceneTree = null
var _out_dir: String = ""
var _prefix: String = ""
var _player: PlayerController = null


## Starts the pit, digs the shaft and saves the shots, then quits.
func run(p_tree: SceneTree, out_dir: String, prefix: String) -> void:
	tree = p_tree
	_out_dir = out_dir
	_prefix = prefix
	SaveService.save_dir = "user://pit_dark_look_saves"
	SaveService.delete_save()
	DirAccess.make_dir_recursive_absolute(_out_dir)
	var level: Node3D = (load("res://levels/pit_site.tscn") as PackedScene).instantiate() as Node3D
	tree.root.add_child(level)
	await _frames(10)
	GameSession.pit.host_start_pit(4242)
	var terrain: PitTerrain = GameSession.ice.block as PitTerrain
	var cfg: PitConfig = terrain.config
	var sy: float = terrain.surface_y()
	terrain.rebuild_all_now()
	await _frames(60)
	_hide_ui(level)
	var player: PlayerController = (level.get_node("%PlayerSpawner") as PlayerSpawner).get_local_player()
	_player = player
	player.set_physics_process(false)
	player.set_process(false)
	var c: Vector2 = cfg.camp_center
	# Like Avery's shot: standing on the ice, looking steeply down.
	if not OS.get_cmdline_user_args().has("shaft") and not OS.get_cmdline_user_args().has("dug"):
		await _views(player, terrain, Vector3(c.x + 7.5, sy + 1.7, c.y + 1.0), Vector3(c.x + 11.0, sy - 5.0, c.y - 1.5), "surface")
	# Shallow digging (Avery: "I would still like to be able to see the ice
	# I've dug"): a 1.2 m hole, a tunnel 4 m sideways from it 0.5 to 1.1 m
	# under the top, and a pocket at 2 m, seen from the surface.
	var dig: Vector2 = c + Vector2(8.0, 5.0)
	var dseed: int = 700000
	var y0: float = sy
	while y0 > sy - 1.2:
		for dx: float in [-0.4, 0.0, 0.4]:
			for dz: float in [-0.4, 0.0, 0.4]:
				GameSession.ice.host_carve_exact(CarveOp.create(Vector3(dig.x + dx, y0, dig.y + dz), 0.4, 0.3, dseed))
				dseed += 1
		y0 -= 0.3
	for i: int in 14:
		for dz: float in [-0.3, 0.3]:
			GameSession.ice.host_carve_exact(CarveOp.create(Vector3(dig.x + 0.6 + i * 0.3, sy - 0.8, dig.y + dz), 0.35, 0.3, dseed))
			dseed += 1
	GameSession.ice.host_carve_exact(CarveOp.create(Vector3(dig.x + 3.0, sy - 2.0, dig.y - 1.5), 0.6, 0.3, dseed))
	terrain.rebuild_all_now()
	terrain.dug_map.rebuild_now()
	if OS.get_cmdline_user_args().has("nodug"):  # before/after: the shader without the dug map
		(terrain.material as ShaderMaterial).set_shader_parameter(&"dug_map_on", false)
	await _frames(30)
	if not OS.get_cmdline_user_args().has("shaft"):
		_set_lamp(0)
		await _view(player, terrain, Vector3(dig.x - 1.5, sy + 1.7, dig.y + 3.5), Vector3(dig.x + 2.5, sy - 1.0, dig.y - 0.5), "dug_lamp0")
	if OS.get_cmdline_user_args().has("quick") or OS.get_cmdline_user_args().has("dug"):
		tree.quit()
		return
	# A 2 m shaft, 12 m deep, beside the centre.
	var shaft: Vector2 = c + Vector2(9.0, -2.0)
	var seed: int = 900000
	var yy: float = sy
	while yy > sy - 12.0:
		for dx: float in [-0.6, 0.0, 0.6]:
			for dz: float in [-0.6, 0.0, 0.6]:
				GameSession.ice.host_carve_exact(CarveOp.create(Vector3(shaft.x + dx, yy, shaft.y + dz), 0.45, 0.3, seed))
				seed += 1
		yy -= 0.3
	terrain.rebuild_all_now()
	await _frames(60)
	if not OS.get_cmdline_user_args().has("shaft"):
		await _views(player, terrain, Vector3(shaft.x + 0.3, sy + 1.7, shaft.y + 1.4), Vector3(shaft.x, sy - 8.0, shaft.y), "shaft_top")
	var down: Vector3 = Vector3(shaft.x + 0.2, sy - 8.0, shaft.y + 0.2)
	await _views(player, terrain, down, down + Vector3(-0.3, -1.6, -1.0), "shaft_8m")
	tree.quit()


# One shot with no light, one with each headlamp level.
func _views(player: PlayerController, terrain: PitTerrain, from: Vector3, at: Vector3, name: String) -> void:
	for level: int in (1 if OS.get_cmdline_user_args().has("quick") else 3):
		_set_lamp(level)
		await _view(player, terrain, from, at, "%s_lamp%d" % [name, level])
	_set_lamp(0)


func _set_lamp(level: int) -> void:
	var lamp: Headlamp = tree.root.find_child("Headlamp", true, false) as Headlamp
	if lamp != null:
		lamp.forced_level = level


func _view(player: PlayerController, terrain: PitTerrain, from: Vector3, at: Vector3, name: String) -> void:
	player.global_position = terrain.to_global(from) - (player.camera.global_position - player.global_position)
	player.camera.look_at(terrain.to_global(at))
	await _frames(12)
	await RenderingServer.frame_post_draw
	var path: String = _out_dir.path_join(_prefix + name + ".png")
	tree.root.get_viewport().get_texture().get_image().save_png(path)
	print("saved ", path)


func _hide_ui(level: Node) -> void:
	for n: Node in level.find_children("*", "CanvasLayer", true, false):
		(n as CanvasLayer).visible = false


func _frames(n: int) -> void:
	for i: int in n:
		await tree.process_frame
