extends RefCounted
## Steps for tools/automation_shots.gd.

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
	console.execute("give_automation")
	level.add_child(_camera)
	_camera.current = true
	_camera.far = 400.0
	var robots: RobotService = GameSession.robots
	var hopper: HopperService = GameSession.hopper
	var conveyor: ConveyorService = GameSession.conveyor
	var pit: PitConfig = GameSession.pit.config
	var c: Vector2 = PitOutline.centre(pit)
	var angle: float = PI * 0.85
	var dir: Vector3 = Vector3(cos(angle), 0.0, sin(angle))
	var rim: float = PitOutline.radius_at(pit, angle)
	var centre: Vector3 = terrain.to_global(Vector3(c.x, terrain.surface_y(), c.y))
	# A robot 4 m inside the rim, a hopper 4 m outside it.
	robots.request_place(centre + dir * (rim - 4.0))
	hopper.request_place(centre + dir * (rim + 4.5), angle)
	robots.host_dig_now(30)
	terrain.rebuild_all_now()
	await _frames(10)
	var robot_at: Vector3 = robots.robot_world(0)
	var top: Vector3 = Vector3(robot_at.x, 0.0, robot_at.z)
	_look(top + dir * -2.5 + Vector3(0.0, 3.2, 1.5), robot_at + Vector3.UP * 0.6)
	await _frames(20)
	await _shot("a01_robot_bore")
	# Ice flying up to the hopper.
	var side: Vector3 = dir.cross(Vector3.UP)
	_look(top + dir * 4.0 + side * 13.0 + Vector3.UP * 5.0, top + dir * 4.0 + Vector3.UP * 2.5)
	var view: AutomationView = level.find_children("*", "AutomationView", true, false)[0] as AutomationView
	robots.host_dig_now(10)
	for i: int in 3:
		robots._launch_wait[0] = 0.0
		robots._process(0.0)
	view.spread_flights()
	await _frames(1)
	await _shot("a02_ice_flying_to_hopper")
	# Conveyor line: hopper -> two belts -> Block Compactor.
	hopper.request_toggle_mode()
	var h: Vector3 = hopper.pos
	var p1: Vector3 = h + side * 1.2
	var p2: Vector3 = p1 + side * 6.0
	var p3: Vector3 = p2 + dir * 5.0
	conveyor.request_place_belt(p1, p2)
	conveyor.request_place_belt(p2, p3)
	conveyor.request_place_compactor(p3 + dir * 1.0, angle + PI * 0.5)
	hopper.host_add(400.0, 400.0)
	_look(h + side * 3.5 + dir * 11.0 + Vector3.UP * 6.5, h + side * 4.0 + dir * 2.5)
	for i: int in 50:
		await _frames(3)
	await _shot("a03_conveyor_line")
	# Bear workers: four hired, three at work, one waiting by the job board.
	for i: int in 4:
		console.execute("bear_hire")
	var workers: WorkerService = GameSession.workers
	workers.request_assign(0, WorkerService.Role.OPERATOR)
	workers.request_assign(1, WorkerService.Role.HAULER)
	workers.request_assign(2, WorkerService.Role.DIGGER)
	for b: int in 8:
		workers._apply_dig(2, 1.0e9)
	terrain.rebuild_all_now()
	_look(h + side * 3.5 + dir * 9.0 + Vector3.UP * 4.0, h + side * 4.0 + dir * 3.0)
	await _frames(15)
	await _shot("a06_bears_at_the_line")
	var board: Vector3 = (level.get_node("WorkerView") as WorkerView).board().global_position
	_look(board + Vector3(3.5, 2.2, 4.5), board + Vector3(1.0, 0.9, 0.0))
	await _frames(10)
	await _shot("a07_job_board")
	var digger: Vector3 = workers.dig_world(2)
	_look(Vector3(digger.x + 0.6, 0.0, digger.z + 1.6) + Vector3.UP * 2.0, digger + Vector3.UP * 0.8)
	await _frames(10)
	await _shot("a08_bear_digging_a_sector")
	var menu: BearRoleMenu = (level.get_node("Automation") as PitSiteAutomation).role_menu
	_look(board + Vector3(3.5, 2.2, 4.5), board + Vector3(1.0, 0.9, 0.0))
	menu.open(3)
	await _frames(5)
	await _shot("a09_right_click_job_menu")
	menu.close()
	# A find with its ice shell, seen from inside a second bore.
	var finds: Array[Specimen] = GameSession.specimen.finds
	for find: Specimen in finds:
		var box: AABB = find.bounds()
		var spot: Vector2 = Vector2(box.get_center().x + box.size.x * 0.5 + 0.3, box.get_center().z)
		var depth: float = terrain.surface_y() - box.position.y
		var others: Array[Vector2] = [robots.robots[0]["spot"] as Vector2]
		if depth > 6.0 or RobotBore.refuse_reason(pit, robots.config, spot, others) != "":
			continue
		robots.request_place(terrain.to_global(Vector3(spot.x, terrain.surface_y(), spot.y)))
		var bites: int = ceili((terrain.surface_y() + 1.5 - box.position.y + 1.0) / robots.config.bite_depth)
		for b: int in bites:
			robots._apply_dig(1, 1.0e9)
			robots._set_bin(1, 0.0)
		robots._set_bin(1, 0.0)
		robots.request_pick_up(1)
		terrain.rebuild_all_now()
		var eye: Vector3 = terrain.to_global(Vector3(spot.x + 0.2, box.end.y + 1.6, spot.y))
		_look(eye, terrain.to_global(Vector3(box.get_center().x, box.position.y, box.get_center().z)))
		var lamp: OmniLight3D = OmniLight3D.new()
		lamp.omni_range = 6.0
		lamp.light_energy = 2.0
		level.add_child(lamp)
		lamp.global_position = eye
		await _frames(20)
		await _shot("a04_find_left_in_its_shell")
		break
	# Overview from high above.
	_look(top + dir * 2.0 + side * 6.0 + Vector3.UP * 20.0 - dir * 14.0, top + dir * 3.0)
	await _frames(10)
	await _shot("a05_overview")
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
