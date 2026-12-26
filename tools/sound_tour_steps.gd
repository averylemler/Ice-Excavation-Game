extends RefCounted
## Steps for tools/sound_tour.gd.

var tree: SceneTree = null
var _level: Node3D = null
var _player: PlayerController = null
var _console: CheatConsole = null
var _terrain: PitTerrain = null
var _camera: Camera3D = Camera3D.new()
var _caption: Label = Label.new()
var _fps: float = 30.0


## Plays `part`, then quits. `fps` is the film's frame rate, `fast` draws plainer.
func run(p_tree: SceneTree, part: String, fps: float, fast: bool) -> void:
	tree = p_tree
	_fps = fps
	SaveService.save_dir = "user://sound_tour_saves_" + part
	SaveService.delete_save()
	tree.root.disable_3d = true  # loading isn't filmed: a software renderer takes a while per frame
	PitLaunch.new_pit_size = 0
	_level = (load("res://levels/pit_site.tscn") as PackedScene).instantiate() as Node3D
	tree.root.add_child(_level)
	await _frames(10)
	_terrain = GameSession.ice.block as PitTerrain
	_terrain.rebuild_all_now()
	await _frames(40)
	_player = (_level.get_node("%PlayerSpawner") as PlayerSpawner).get_local_player()
	_console = _level.get_node("%CheatConsole") as CheatConsole
	for line: String in ["cold_off", "cave_ins_off", "time noon"]:
		_console.execute(line)
	_level.add_child(_camera)
	_add_caption()
	if fast:
		tree.root.msaa_3d = Viewport.MSAA_DISABLED
		tree.root.scaling_3d_scale = 0.5
		(_level.get_node("Environment") as WorldEnvironment).environment.ssao_enabled = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	var parts: Dictionary[String, Callable] = {"walk": _walk, "dig": _dig, "deep": _deep, "machines": _machines,
		"bears": _bears, "night": _night}
	await parts[part].call()
	print("CUT %.3f" % (Engine.get_process_frames() / _fps))
	print("SOUNDS %s" % Sfx.counts)
	tree.quit()


# From here on the picture counts.
func _film() -> void:
	_terrain.rebuild_all_now()
	tree.root.disable_3d = false
	await _frames(6)
	Sfx.counts.clear()
	print("FILM %.3f" % (Engine.get_process_frames() / _fps))


# On the pit's surface, 3 m from the camp deck.
func _on_ice() -> Vector3:
	var camp: Rect2 = GameSession.pit.config.camp_rect()
	return _terrain.to_global(Vector3(camp.end.x + 3.0, _terrain.surface_y() + 0.1, camp.get_center().y))


# On the snow, 3 m past the pit's rim.
func _on_snow() -> Vector3:
	var pit: PitConfig = GameSession.pit.config
	var c: Vector2 = PitOutline.centre(pit)
	return _terrain.to_global(Vector3(c.x + PitOutline.radius_at(pit, 0.0) + 3.0, _terrain.surface_y() + 0.1, c.y))


func _walk() -> void:
	_player.head.rotation.x = -0.25
	await _film()
	_say("Footsteps on wood, with wind")
	Input.action_press(InputActions.MOVE_FORWARD)
	await _seconds(3.0)
	for step: Array in [["Ice", _on_ice()], ["Snow", _on_snow()]]:
		_player.teleport_to(step[1] as Vector3)
		_player.rotation.y = -PI * 0.5
		_player.head.rotation.x = -0.35
		_say("Footsteps on %s" % (step[0] as String).to_lower())
		await _seconds(2.5)
	Input.action_press(InputActions.SPRINT)
	_say("Running")
	await _seconds(2.0)
	Input.action_release(InputActions.SPRINT)
	Input.action_release(InputActions.MOVE_FORWARD)
	_player.teleport_to((_level.get_node("%SpawnPoint") as Node3D).global_position)
	_say("Selling a full pack")
	_console.execute("fill_pack")
	_look_from(_player.camera.global_position, GameSession.workers.shop_world() + Vector3.UP * 1.4, true)
	await _seconds(0.8)
	GameSession.economy.request_sell()
	await _seconds(2.5)
	_say("Buying an upgrade")
	_console.execute("add_money 5000")
	GameSession.upgrades.request_buy(&"bigger_pack_1")
	await _seconds(1.5)


func _dig() -> void:
	var at: Vector3 = _on_ice()
	var tools: Array = [[&"toothpick", "Toothpick"], [&"chisel", "Chisel"], [&"steel_pickaxe", "Steel pickaxe"],
		[&"jackhammer", "Jackhammer"], [&"blowtorch", "Blowtorch"], [&"mining_laser", "Mining laser"]]
	for entry: Array in tools:
		_console.execute("give_tool %s" % entry[0])
	_player.teleport_to(at + Vector3.UP * 0.1)
	_player.head.rotation.x = -0.75
	_player.tool_user.equip(&"toothpick")
	await _film()
	for entry: Array in tools:
		_player.tool_user.equip(entry[0] as StringName)
		_say(entry[1] as String)
		await _seconds(0.5)
		Input.action_press(InputActions.USE_TOOL)
		for i: int in 24:
			await _seconds(0.125)
			_player.rotate_y(0.045)
			GameSession.inventory.host_remove_ice(_player.get_multiplayer_authority(), 1.0e6)
		Input.action_release(InputActions.USE_TOOL)
		await _seconds(0.4)
	_say("A big piece breaks free")
	await _seconds(0.4)
	var top: Vector3 = _player.global_position + _player.global_basis * Vector3(0.0, 0.0, -1.9)
	await _cut_free(Vector3(top.x, _terrain.to_global(Vector3.UP * _terrain.surface_y()).y, top.z))
	await _seconds(2.0)


# Digs a trench around a lump of ice, then under it, until it breaks off.
func _cut_free(top: Vector3) -> void:
	var seed: int = 90
	for y: float in [0.0, -0.2, -0.4]:
		for i: int in 12:
			_exact(top + Vector3(cos(i * TAU / 12.0) * 0.42, y, sin(i * TAU / 12.0) * 0.42), 0.2, seed + i)
		await _seconds(0.1)
	for i: int in 9:
		_exact(top + Vector3(-0.4 + 0.1 * i, -0.45, 0.0), 0.3, seed + 20 + i)


func _exact(at: Vector3, radius: float, seed: int) -> void:
	GameSession.ice.host_carve_exact(CarveOp.create(_terrain.to_local(at), radius, 0.1, seed, 0.0, 0.0))


func _deep() -> void:
	var at: Vector3 = _on_ice()
	_player.teleport_to(at)
	_console.execute("pit_shaft 14")
	_player.teleport_to(at + Vector3.DOWN * 13.6)
	_console.execute("give_tool jackhammer")
	_console.execute("give_tool steel_pickaxe")
	_player.head.rotation.x = -0.3
	await _seconds(3.0)
	await _film()
	_say("Deep in the pit: the wind is gone and hits echo")
	await _seconds(1.5)
	for i: int in 2:
		Input.action_press(InputActions.USE_TOOL)
		await _seconds(2.0)
		Input.action_release(InputActions.USE_TOOL)
		GameSession.inventory.host_remove_ice(_player.get_multiplayer_authority(), 1.0e6)
		await _seconds(1.5)
	_say("Cave-in warning: get out!")
	var service: CaveInService = GameSession.cave_ins
	service.host_start_cave_in(_player.get_multiplayer_authority(), _player.global_position)
	_player.head.rotation.x = 0.5
	await _seconds(service.config.warning_seconds + service.config.fall_seconds + 1.5)


func _machines() -> void:
	_console.execute("give_automation")
	var pit: PitConfig = GameSession.pit.config
	var c: Vector2 = PitOutline.centre(pit)
	var angle: float = PI * 0.85
	var dir: Vector3 = Vector3(cos(angle), 0.0, sin(angle))
	var side: Vector3 = dir.cross(Vector3.UP)
	var rim: float = PitOutline.radius_at(pit, angle)
	var centre: Vector3 = _terrain.to_global(Vector3(c.x, _terrain.surface_y(), c.y))
	GameSession.robots.host_build(centre + dir * (rim - 4.0))
	GameSession.hopper.host_build(centre + dir * (rim + 4.5), angle)
	GameSession.robots.host_dig_now(12)
	var hopper: Vector3 = GameSession.hopper.hoppers[0]["pos"]
	var a: Vector3 = hopper + side * 1.2
	var b: Vector3 = a + side * 6.0
	GameSession.conveyor.host_build_belt(a, b)
	GameSession.conveyor.host_build_belt(b, b + dir * 5.0)
	GameSession.conveyor.host_build_compactor(b + dir * 6.0, angle + PI * 0.5)
	var robot: Vector3 = GameSession.robots.robot_world(0)
	_camera.current = true
	_look_from(Vector3(robot.x, 0.0, robot.z) - dir * 2.5 + side * 1.5 + Vector3.UP * 3.2, robot + Vector3.UP * 0.6)
	await _film()
	_say("Ice Robot boring, then firing its ice")
	for i: int in 3:
		await _seconds(1.5)
		GameSession.robots._launch_wait[0] = 0.0
	_look_from(hopper + dir * 5.0 - side * 2.5 + Vector3.UP * 3.0, hopper + Vector3.UP)
	_say("Ice landing in the Hopper")
	GameSession.robots._launch_wait[0] = 0.0
	await _seconds(3.0)
	GameSession.hopper.host_add(400.0, 400.0)
	GameSession.conveyor._apply_press(0, IceLoad.loose(130.0, 130.0))  # nearly a block already
	_look_from(b + dir * 8.0 + side * 3.5 + Vector3.UP * 3.0, b + dir * 3.5 + Vector3.UP * 0.5)
	_say("Conveyor belt and Block Compactor")
	await _seconds(10.0)


func _bears() -> void:
	_console.execute("village_build 9 2")
	var view: VillageView = (_level.get_node("Village") as VillageSite).view
	view.finish_all()
	var town: Node3D = view.looks_anchor
	_camera.current = true
	_look_from(town.to_global(Vector3(-1.0, 1.9, 12.0)), town.to_global(Vector3(0.0, 1.4, 0.0)))
	await _seconds(2.0)
	await _film()
	_say("Bearville by day")
	await _seconds(6.0)
	_say("A bear walks up, says hello and builds")
	var bear: PolarBear = PolarBear.new()
	_level.add_child(bear)
	var from: Vector3 = town.to_global(Vector3(-4.0, 0.0, 2.0))
	var to: Vector3 = town.to_global(Vector3(-1.8, 0.0, 9.6))
	bear.look_at_from_position(from, to, Vector3.UP, true)
	bear.pose = PolarBear.Pose.WALK
	for i: int in int(4.0 * _fps):
		bear.global_position = from.lerp(to, i / (4.0 * _fps))
		await _frames(1)
	bear.pose = PolarBear.Pose.BUILD
	await _seconds(4.0)
	bear.queue_free()


func _night() -> void:
	_player.head.rotation.x = 0.1
	_console.execute("time night")
	await _seconds(3.0)
	await _film()
	_say("Night at camp: a lonelier wind and the heater")
	for i: int in 70:
		await _seconds(0.1)
		_player.rotate_y(0.03)


func _add_caption() -> void:
	var layer: CanvasLayer = CanvasLayer.new()
	layer.layer = 120
	_level.add_child(layer)
	_caption.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, 190)
	_caption.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_caption.add_theme_font_size_override("font_size", 34)
	_caption.add_theme_color_override("font_outline_color", Color.BLACK)
	_caption.add_theme_constant_override("outline_size", 12)
	layer.add_child(_caption)


func _say(text: String) -> void:
	_caption.text = text


# Points the filming camera (or the player's own eyes) at something.
func _look_from(from: Vector3, at: Vector3, own_eyes: bool = false) -> void:
	if own_eyes:
		var flat: Vector3 = Vector3(at.x, _player.global_position.y, at.z)
		_player.look_at(flat, Vector3.UP)
		_player.head.rotation.x = 0.0
	else:
		_camera.global_position = from
		_camera.look_at(at, Vector3.UP)


func _seconds(seconds: float) -> void:
	await tree.create_timer(seconds).timeout


func _frames(n: int) -> void:
	for i: int in n:
		await tree.process_frame
