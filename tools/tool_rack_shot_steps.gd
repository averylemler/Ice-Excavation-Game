extends RefCounted
## Steps for tools/tool_rack_shots.gd.

var tree: SceneTree = null
var _out_dir: String = ""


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
	await _frames(40)
	var player: PlayerController = (level.get_node("%PlayerSpawner") as PlayerSpawner).get_local_player()
	var console: CheatConsole = level.get_node("%CheatConsole") as CheatConsole
	for cheat: String in ["cold_off", "cave_ins_off", "unlock_tools", "time noon", "time_speed 0"]:
		console.execute(cheat)
	for id: StringName in [&"spoon", &"chisel", &"hand_saw", &"ice_auger", &"hair_dryer"]:
		GameSession.tool_rack.request_store(id)
	# The rack beside the tool shop, with the stored tools on its pegs.
	var rack: Node3D = level.find_children("ToolRack", "ToolRackView", true, false)[0] as Node3D
	var front: Vector3 = rack.global_position + rack.global_basis.z * 2.4 + Vector3.UP * 0.1 - rack.global_basis.x * 0.8
	player.teleport_to(front)
	await _frames(10)
	_look(player, rack.global_position + Vector3.UP * 0.9 - rack.global_basis.x * 0.5)
	await _frames(20)
	await _shot("r01_rack_beside_the_shop")
	console.execute("rack_open")
	await _frames(10)
	await _shot("r02_rack_screen")
	(level.find_children("ToolRackPanel", "ToolRackPanel", true, false)[0] as ToolRackPanel).close()
	# A chainsaw grid (Avery's pattern): outline, strips, lines across.
	for i: int in range(1, 7):
		GameSession.upgrades.host_unlock(StringName("bigger_pack_%d" % i))
	var config: PitConfig = GameSession.pit.config
	var top: float = terrain.surface_y()
	var spot: Vector3 = Vector3(config.camp_center.x + 6.0, top, config.camp_center.y + 1.0)
	var world_spot: Vector3 = terrain.to_global(spot)
	player.tool_user.equip(&"chainsaw")
	var h: float = 0.75
	var c: Array[Vector3] = [spot + Vector3(-h, 0, -h), spot + Vector3(h, 0, -h), spot + Vector3(h, 0, h), spot + Vector3(-h, 0, h)]
	for i: int in 4:
		GameSession.saws.host_saw_exact(PackedVector3Array([c[i], c[(i + 1) % 4]]), Vector3.DOWN, &"chainsaw")
	terrain.rebuild_all_now()
	player.teleport_to(world_spot + Vector3(0.0, 0.05, 2.4))
	await _frames(10)
	_look(player, world_spot + Vector3.DOWN * 0.3)
	await _frames(20)
	await _shot("r03_chainsaw_outline")
	for x: float in [-0.375, 0.0, 0.375]:
		GameSession.saws.host_saw_exact(PackedVector3Array([spot + Vector3(x, 0, -h + 0.1), spot + Vector3(x, 0, h - 0.1)]),
				Vector3.DOWN, &"chainsaw")
	terrain.rebuild_all_now()
	await _frames(20)
	_look(player, world_spot + Vector3.DOWN * 0.3)
	await _frames(5)
	await _shot("r04_grid_cut_into_the_pack")
	print("pack: %.0f L, blocks left: %d" % [GameSession.inventory.get_litres(1), GameSession.blocks.blocks.size()])
	tree.quit()


func _look(player: PlayerController, at: Vector3) -> void:
	var flat: Vector3 = Vector3(at.x, player.global_position.y, at.z)
	player.look_at(flat, Vector3.UP)
	player.rotation.x = 0.0
	player.rotation.z = 0.0
	var eye: Vector3 = player.camera.global_position
	player.head.rotation.x = -atan2(eye.y - at.y, Vector2(eye.x - at.x, eye.z - at.z).length())


func _frames(n: int) -> void:
	for i: int in n:
		await tree.process_frame


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = tree.root.get_viewport().get_texture().get_image()
	var path: String = _out_dir.path_join(name + ".png")
	img.save_png(path)
	print("saved ", path)
