extends RefCounted
## Steps for tools/line_machine_shots.gd.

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
	for line: String in ["cold_off", "cave_ins_off", "give_automation", "give_line_machines", "bear_hire", "bear_role 1 artist"]:
		console.execute(line)
	level.add_child(_camera)
	_camera.current = true
	_camera.far = 400.0
	var pit: PitConfig = GameSession.pit.config
	var y: float = terrain.global_position.y + terrain.surface_y()
	var c: Vector2 = PitOutline.centre(pit)
	var shop: Vector3 = GameSession.workers.shop_world()
	var angle: float = atan2(shop.z - c.y, shop.x - c.x) - 0.45
	var out: Vector3 = Vector3(cos(angle), 0.0, sin(angle))
	var side: Vector3 = out.cross(Vector3.UP)
	var base: Vector3 = Vector3(c.x, y, c.y) + out * (PitOutline.radius_at(pit, angle) + 9.0)
	var yaw: float = atan2(out.x, out.z)
	var hopper: HopperService = GameSession.hopper
	var conveyor: ConveyorService = GameSession.conveyor
	var machines: LineMachineService = GameSession.line_machines
	# hopper -> silo -> sorter -> two compactors -> polisher / splitter -> chutes
	var silo: Vector3 = base + side * 5.0
	var sorter: Vector3 = base + side * 10.0
	var comp_a: Vector3 = sorter + side * 5.0
	var comp_b: Vector3 = sorter + out * 5.0
	var splitter: Vector3 = comp_a + side * 5.0
	var polisher: Vector3 = comp_b + side * 5.0
	var chute_a: Vector3 = splitter + side * 4.0 + out * 2.0
	var chute_b: Vector3 = splitter + side * 4.0 - out * 2.0
	hopper.host_build(base, yaw)
	machines.host_build(LineMachineList.SILO, silo, yaw)
	machines.host_build(LineMachineList.SORTER, sorter, yaw)
	machines.host_build(LineMachineList.SPLITTER, splitter, yaw)
	machines.host_build(LineMachineList.POLISHER, polisher, yaw)
	for at: Vector3 in [comp_a, comp_b]:
		conveyor.host_build_compactor(at, yaw)
	for at: Vector3 in [chute_a, chute_b]:
		conveyor.host_build_chute(at, yaw)
	for pair: Array in [[base, silo], [silo, sorter], [sorter, comp_a], [sorter, comp_b], [comp_a, splitter], [comp_b, polisher],
			[splitter, chute_a], [splitter, chute_b]]:
		var a: Vector3 = pair[0]
		var b: Vector3 = pair[1]
		conveyor.host_build_belt(AutomationLine.port(a, b, 1.0), AutomationLine.port(b, a, 1.0))
	machines.host_arrive("b:1", IceLoad.loose(4000.0, 4000.0 * pit.layers[4].value_multiplier))
	machines.host_arrive("b:1", IceLoad.loose(3000.0, 3000.0))
	for i: int in 900:
		conveyor._process(0.1)
		machines._process(0.1)
		GameSession.workers.artist._process(0.1)
	console.execute("sculpture_give")
	GameSession.workers.artist._process(0.1)
	await _frames(30)
	print("\n".join(machines.debug_lines() + conveyor.debug_lines() + GameSession.workers.artist.debug_lines()))
	var middle: Vector3 = base + side * 12.0 + out * 2.0
	_look(middle + out * 15.0 + Vector3.UP * 10.0, middle)
	await _frames(20)
	await _shot("l01_factory")
	_look(silo + side * 2.5 + out * 6.5 + Vector3.UP * 3.0, silo + side * 2.5 + Vector3.UP * 1.5)
	await _frames(20)
	await _shot("l02_silo_and_sorter")
	_look(splitter + side * 1.5 + out * 6.0 + Vector3.UP * 3.0, splitter + side * 1.0 + Vector3.UP * 0.8)
	await _frames(20)
	await _shot("l03_splitter")
	_look(polisher + out * 7.0 + side * 4.0 + Vector3.UP * 2.6, polisher + out * 1.6 + Vector3.UP * 1.0)
	await _frames(20)
	await _shot("l04_artist_and_polisher")
	var artist: WorkerArtist = GameSession.workers.artist
	for i: int in 6:
		console.execute("sculpture_give")
		artist.request_put_up(artist.waiting()[0]["id"] as int)
	var layout: VillageLayout = VillageLayout.new(GameSession.village.config, pit)
	var near: Vector3 = (layout.street_spot(4).origin + layout.street_spot(5).origin) * 0.5
	var town: Vector3 = layout.centre()
	_look(near + (near - town).normalized() * 6.0 + Vector3.UP * 2.6, town + Vector3.UP * 0.5)
	await _frames(20)
	await _shot("l05_sculptures_in_bearville")
	var automation: PitSiteAutomation = level.get_node("Automation") as PitSiteAutomation
	automation.sorter_box.open(2)
	await _frames(8)
	await _shot("l06_sorter_box")
	automation.sorter_box.close()
	console.execute("sculpture_give")
	automation.sculpture_box.open(artist.waiting()[0]["id"] as int)
	await _frames(8)
	await _shot("l07_sculpture_box")
	automation.sculpture_box.close()
	(level.get_node("Ui") as PitSiteUi).build_menu.open()
	await _frames(8)
	await _shot("l08_build_menu")
	(level.get_node("Ui") as PitSiteUi).build_menu.close()
	automation.roster.open(0)
	await _frames(8)
	await _shot("l09_bear_list")
	tree.quit()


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
