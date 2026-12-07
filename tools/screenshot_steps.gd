extends RefCounted
## Steps for tools/screenshot.gd.

var tree: SceneTree = null
var _out_dir: String = ""


func run(p_tree: SceneTree, out_dir: String) -> void:
	tree = p_tree
	_out_dir = out_dir

	SaveService.save_dir = "user://screenshot_saves"
	SaveService.delete_save()
	DirAccess.make_dir_recursive_absolute(_out_dir)
	var level: Node3D = (load("res://levels/dig_site.tscn") as PackedScene).instantiate() as Node3D
	tree.root.add_child(level)
	await _frames(10)
	var player: PlayerController = (level.get_node("%PlayerSpawner") as PlayerSpawner).get_local_player()
	var console: CheatConsole = level.get_node("%CheatConsole") as CheatConsole
	await _shot("00_first_level")
	console.execute("unlock_all_levels")
	GameSession.progression.request_start_level(GameSession.progression.index_of(&"arctic_fox"))
	await _frames(10)
	await _shot("01_start")
	# Dig a trench toward the fox from the front face, like a player would.
	var block: IceBlock = GameSession.ice.block as IceBlock
	var seed: int = 1
	for y: float in [0.55, 0.65, 0.75, 0.85]:
		for x: float in [0.45, 0.6, 0.75, 0.9, 1.05]:
			for depth: float in [1.5, 1.4, 1.3, 1.2, 1.1, 1.0]:
				GameSession.ice.host_carve_exact(CarveOp.create(Vector3(x, y, depth), 0.1, 0.35, seed))
				seed += 1
	await _frames(20)
	player.global_position = block.to_global(Vector3(0.75, 0.0, 2.6))
	await _frames(5)
	await _shot("02_trench")
	(level.get_node("%CheatConsole") as CheatConsole).execute("specimen_reveal 92")
	GameSession.ice.host_carve_exact(CarveOp.create(Vector3(0.1, 1.5, 0.1), 0.05, 0.3, 99))
	await _frames(30)
	player.global_position = block.to_global(Vector3(0.75, 0.0, 2.4))
	player.head.rotation.x = -0.35
	await _frames(5)
	await _shot("03_freed")
	var menu: DigMenu = level.get_node("%DigMenu") as DigMenu
	menu.open()
	await _frames(5)
	await _shot("04_dig_menu")
	menu.close()
	# Every tool in the hand, then the shop's tech tree.
	console.execute("unlock_tools")
	player.global_position = block.to_global(Vector3(0.75, 0.0, 2.2))
	player.head.rotation.x = -0.2
	for tool: ToolDefinition in ToolCatalog.get_all():
		player.tool_user.equip(tool.id)
		await _frames(3)
		await _shot("05_tool_%02d_%s" % [tool.tier, tool.id])
	var shop: ShopPanel = level.find_child("ShopPanel", true, false) as ShopPanel
	shop.open()
	var tabs: TabContainer = shop.find_children("*", "TabContainer", true, false)[0] as TabContainer
	tabs.current_tab = 1
	await _frames(5)
	await _shot("06_tech_tree")
	tree.quit()


func _frames(n: int) -> void:
	for i: int in n:
		await tree.process_frame


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = tree.root.get_viewport().get_texture().get_image()
	var path: String = _out_dir.path_join(name + ".png")
	img.save_png(path)
	print("saved ", path)


## Gallery mode (pass "gallery" after the folder): every find, uncovered.
func run_gallery(p_tree: SceneTree, out_dir: String) -> void:
	tree = p_tree
	_out_dir = out_dir
	SaveService.save_dir = "user://screenshot_saves"
	SaveService.delete_save()
	DirAccess.make_dir_recursive_absolute(_out_dir)
	var level: Node3D = (load("res://levels/dig_site.tscn") as PackedScene).instantiate() as Node3D
	tree.root.add_child(level)
	await _frames(10)
	var console: CheatConsole = level.get_node("%CheatConsole") as CheatConsole
	var player: PlayerController = (level.get_node("%PlayerSpawner") as PlayerSpawner).get_local_player()
	console.execute("unlock_all_levels")
	var prog: ProgressionService = GameSession.progression
	for i: int in prog.get_level_count():
		prog.request_start_level(i)
		console.execute("specimen_reveal 95")
		await _frames(40)
		var size: Vector3 = (GameSession.ice.block as IceBlock).volume.block_size
		player.global_position = Vector3(0.0, 0.0, size.z * 0.5 + maxf(1.6, size.y * 0.9))
		player.head.rotation.x = -0.25
		await _frames(5)
		await _shot("%02d_%s" % [i + 1, prog.current_definition().id])
	tree.quit()
