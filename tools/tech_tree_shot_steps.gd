extends RefCounted
## Steps for tools/tech_tree_shots.gd: opens the pit, buys a few upgrades with
## cheats, then shoots the tech tree on every category.

var tree: SceneTree = null
var _out_dir: String = ""


## Takes every shot, then quits.
func run(p_tree: SceneTree, out_dir: String) -> void:
	tree = p_tree
	_out_dir = out_dir
	SaveService.save_dir = "user://screenshot_saves"
	SaveService.delete_save()
	DirAccess.make_dir_recursive_absolute(_out_dir)
	PitLaunch.new_pit_size = 0
	var level: Node3D = (load("res://levels/pit_site.tscn") as PackedScene).instantiate() as Node3D
	tree.root.add_child(level)
	await _frames(10)
	GameSession.pit.host_start_pit(4242)
	await _frames(20)
	var console: CheatConsole = level.get_node("%CheatConsole") as CheatConsole
	for command: String in ["cold_off", "cave_ins_off", "depth_reach 8", "add_money 12000",
			"unlock_upgrade tool_spoon", "unlock_upgrade tool_chisel", "unlock_upgrade tool_ice_pick",
			"unlock_upgrade scanner_1", "unlock_upgrade bigger_pack_1", "unlock_upgrade bigger_pack_2",
			"unlock_upgrade swing_speed_1", "unlock_upgrade ice_robot", "unlock_upgrade bear_claws",
			"unlock_upgrade headlamp_1", "unlock_upgrade owls_appraisal"]:
		console.execute(command)
	var shop: ShopPanel = level.get_node("%ShopPanel") as ShopPanel
	shop.open()
	for category: TechCategory in GameSession.upgrades.tech_tree.categories:
		shop.show_category(category.id)
		await _frames(8)
		await _shot("t_%s" % category.id)
	shop.select_upgrade(&"tool_hair_dryer")
	await _frames(8)
	await _shot("t_tools_cross_category")
	shop.close()
	tree.quit()


func _frames(count: int) -> void:
	for i: int in count:
		await tree.process_frame


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var image: Image = tree.root.get_viewport().get_texture().get_image()
	image.save_png(_out_dir.path_join(name + ".png"))
	print("shot ", name)
