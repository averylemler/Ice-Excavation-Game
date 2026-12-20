extends RefCounted
## Steps for tools/saw_shots.gd.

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
	console.execute("cold_off")
	console.execute("cave_ins_off")
	console.execute("unlock_tools")
	player.tool_user.equip(&"hand_saw")
	var sawing: PitSiteSawing = level.get_node("Sawing") as PitSiteSawing
	var config: PitConfig = GameSession.pit.config
	var top: float = terrain.surface_y()
	var spot: Vector3 = Vector3(config.camp_center.x + 6.0, top, config.camp_center.y + 1.0)
	var world_spot: Vector3 = terrain.to_global(spot)
	player.teleport_to(world_spot + Vector3(0.0, 0.05, 1.6))
	await _frames(10)
	_look(player, world_spot)
	await _frames(10)
	# A square drawn on the ice, then the saw part way round it.
	var line: PackedVector3Array = PackedVector3Array()
	var normals: PackedVector3Array = PackedVector3Array()
	for p: Vector3 in SawCheats.square(spot, 0.6):
		line.append(terrain.to_global(p))
		normals.append(Vector3.UP)
	sawing.drawer.show_preview(line, normals, 0.0)
	await _frames(5)
	await _shot("s01_line_drawn")
	sawing.drawer.show_preview(line, normals, 1.3)
	await _frames(5)
	await _shot("s02_sawing_along")
	sawing.drawer.show_preview(PackedVector3Array(), PackedVector3Array(), 0.0)
	GameSession.saws.host_saw_exact(SawCheats.square(spot, 0.6), Vector3.DOWN, &"hand_saw")
	terrain.rebuild_all_now()
	player.teleport_to(world_spot + Vector3(0.9, 0.05, 0.9))
	await _frames(10)
	_look(player, world_spot + Vector3.DOWN * 0.15)
	await _frames(20)
	await _shot("s03_block_popped_out")
	var block: IceBlock = GameSession.blocks.blocks.values()[0] if not GameSession.blocks.blocks.is_empty() else null
	if block != null:
		console.execute("saw_split %d chainsaw" % block.id)
		for id: int in GameSession.blocks.blocks.keys():
			var box: AABB = GameSession.blocks.get_block(id).bounds()
			GameSession.saws.host_saw_exact(PackedVector3Array([Vector3(box.get_center().x, box.end.y, box.position.z),
				Vector3(box.get_center().x, box.end.y, box.end.z)]), Vector3.DOWN, &"chainsaw", id)
		GameSession.inventory.host_remove_ice(1, 99999.0)
		var first: int = GameSession.blocks.blocks.keys()[0]
		GameSession.blocks.request_pick_up(first)
	await _frames(20)
	_look(player, world_spot + Vector3.DOWN * 0.15)
	await _frames(5)
	await _shot("s04_sawn_into_pieces")
	print("blocks: ", console.execute("blocks_list"))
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
