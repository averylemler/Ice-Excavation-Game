extends RefCounted
## Steps for tools/screenshot.gd: the open pit (camp, a mound, a scan, the
## menu, every tool, the shop) and, in gallery mode, every find on its own.

var tree: SceneTree = null
var _out_dir: String = ""


## Normal mode: shots of the pit at a fixed seed.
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
	await _shot("00_camp")
	var sy: float = terrain.surface_y()
	var mound: AABB = GameSession.pit.mounds[0]
	var c: Vector3 = mound.get_center()
	player.teleport_to(terrain.to_global(Vector3(c.x, sy, c.z + 4.0)))
	player.rotation.y = 0.0
	player.head.rotation.x = -0.25
	await _frames(30)
	await _shot("01_mound")
	var scanner: Scanner = level.get_node("Scanner") as Scanner
	scanner.scan(true)
	await _frames(5)
	await _shot("02_scan")
	var menu: PitMenu = level.get_node("%PitMenu") as PitMenu
	menu.open()
	await _frames(5)
	await _shot("03_pit_menu")
	menu.close()
	console.execute("unlock_tools")
	player.head.rotation.x = -0.2
	for tool: ToolDefinition in ToolCatalog.get_all():
		player.tool_user.equip(tool.id)
		await _frames(3)
		await _shot("04_tool_%s%02d_%s" % ["heat_" if tool.melts else "", tool.rank, tool.id])
	var shop: ShopPanel = level.find_child("ShopPanel", true, false) as ShopPanel
	shop.open()
	var tabs: TabContainer = shop.find_children("*", "TabContainer", true, false)[0] as TabContainer
	tabs.current_tab = 1
	await _frames(5)
	await _shot("05_tech_tree")
	tree.quit()


## Gallery mode (pass "gallery" after the folder): every find in
## data/specimens/, alone in front of the camera.
func run_gallery(p_tree: SceneTree, out_dir: String) -> void:
	tree = p_tree
	_out_dir = out_dir
	DirAccess.make_dir_recursive_absolute(_out_dir)
	var stage: Node3D = Node3D.new()
	tree.root.add_child(stage)
	var env: WorldEnvironment = WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.55, 0.65, 0.75)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.7, 0.75, 0.8)
	stage.add_child(env)
	var sun: DirectionalLight3D = DirectionalLight3D.new()
	sun.rotation = Vector3(-0.9, 0.6, 0.0)
	stage.add_child(sun)
	var camera: Camera3D = Camera3D.new()
	stage.add_child(camera)
	camera.current = true
	for res: Resource in ResourceCatalog.load_all("res://data/specimens"):
		var def: SpecimenDefinition = res as SpecimenDefinition
		var find: Node3D = def.scene.instantiate() as Node3D
		stage.add_child(find)
		var size: float = maxf(def.block_size.x, maxf(def.block_size.y, def.block_size.z))
		camera.position = Vector3(size * 0.8, size * 0.45, size * 1.0)  # three-quarter view
		camera.look_at(Vector3.ZERO)
		await _frames(5)
		await _shot("find_%s" % def.id)
		find.queue_free()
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
