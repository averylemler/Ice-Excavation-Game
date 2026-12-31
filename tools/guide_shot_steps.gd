extends RefCounted
## Steps for tools/guide_shots.gd.

const SEED: int = 4242

var tree: SceneTree = null
var _level: Node3D = null
var _site: PitSiteGuide = null
var _player: PlayerController = null
var _console: CheatConsole = null
var _terrain: PitTerrain = null
var _out: String = ""
var _look: Vector3 = Vector3.INF
var _filming: bool = false
var _fps: float = 1.0


## Plays `part`, saving pictures to `out`, then quits. `fps` > 0 = being filmed.
func run(p_tree: SceneTree, part: String, out: String, fps: float) -> void:
	tree = p_tree
	_out = out
	_filming = fps > 0.0
	DirAccess.make_dir_recursive_absolute(out)
	GameSettings.path = "user://guide_shots_%s.cfg" % part
	GameSettings.current().forget_hints()
	_fps = maxf(fps, 1.0)
	SaveService.save_dir = "user://guide_shots_" + part
	SaveService.delete_save()
	tree.root.disable_3d = true  # loading isn't filmed
	PitLaunch.new_pit_size = 1
	_level = (load("res://levels/pit_site.tscn") as PackedScene).instantiate() as Node3D
	tree.root.add_child(_level)
	await _frames(10)
	GameSession.pit.host_start_pit(SEED)
	_terrain = GameSession.ice.block as PitTerrain
	_terrain.rebuild_all_now()
	_player = (_level.get_node("%PlayerSpawner") as PlayerSpawner).get_local_player()
	_console = _level.get_node("%CheatConsole") as CheatConsole
	_site = _level.get_node("GuideSite") as PitSiteGuide
	if _filming:  # plainer, for a PC without a graphics card
		(_level.get_node("Environment") as WorldEnvironment).environment.ssao_enabled = false
		tree.root.msaa_3d = Viewport.MSAA_DISABLED
		tree.root.scaling_3d_scale = 0.6
	else:  # only the pictures are drawn; needs --fixed-fps 60, and no GPU particles in the shot
		RenderingServer.render_loop_enabled = false
	var loading: LoadingScreen = _level.get_node("%LoadingScreen") as LoadingScreen
	while loading.is_open():
		await tree.process_frame
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	tree.process_frame.connect(_turn_head)
	var parts: Dictionary[String, Callable] = {"arrive": _arrive, "dig": _dig, "sell": _sell, "find": _find, "night": _night}
	await parts[part].call()
	print("CUT %.3f" % (Engine.get_process_frames() / _fps))
	SaveService.delete_save()
	tree.quit()


# From here on the picture counts.
func _film() -> void:
	tree.root.disable_3d = false
	await _frames(4)
	print("FILM %.3f" % (Engine.get_process_frames() / _fps))


func _arrive() -> void:
	while _site.bear.bear == null:
		await tree.process_frame
	var bear: PolarBear = _site.bear.bear
	await _film()
	_look = bear.global_position + Vector3.UP * 1.4
	await _seconds(2.0)
	await _shot("g01_bear_greets")
	await _follow(bear, 8.0)
	Input.action_release(InputActions.MOVE_FORWARD)
	await _seconds(1.5)
	await _shot("g02_bear_shows_where_to_dig")
	await _seconds(1.0)


func _dig() -> void:
	await _at_mound()
	await _film()
	Input.action_press(InputActions.USE_TOOL)
	await _seconds(2.5)
	GameSession.inventory.host_add_ice(Net.local_peer_id(), 22.0)
	await _seconds(2.0)
	await _shot("g03_chipping")
	await _seconds(1.5)
	Input.action_release(InputActions.USE_TOOL)
	_console.execute("fill_pack")
	await _seconds(3.2)
	await _shot("g04_pack_full")
	await _seconds(1.5)


func _sell() -> void:
	await _at_mound()
	_console.execute("fill_pack")
	var stand: Vector3 = _site.spot(&"stand")
	var front: Vector3 = stand + Vector3(-stand.x, 0.0, -stand.z).normalized() * 2.6
	_player.teleport_to(front + Vector3(-stand.x, 0.0, -stand.z).normalized() * 5.0 + Vector3.UP * 0.1)
	_look = stand + Vector3.UP * 1.5
	await _seconds(11.0)  # the bear walks back to its stand
	await _film()
	Input.action_press(InputActions.MOVE_FORWARD)
	while _player.global_position.distance_to(front) > 0.6:
		await tree.process_frame
	Input.action_release(InputActions.MOVE_FORWARD)
	_look = stand.lerp(_site.bear.bear.global_position, 0.6) + Vector3.UP * 1.7  # the counter and the bear beside it
	await _seconds(1.5)
	await _shot("g05_sell_at_the_stand")
	GameSession.economy.request_sell()
	await _seconds(3.6)
	GameSession.economy.host_add_money(20, &"test")
	await _seconds(0.6)
	var shop: Vector3 = _site.spot(&"shop")
	_player.teleport_to(shop + Vector3(-2.2, 0.0, 3.6))
	_look = shop + Vector3.UP * 0.6
	await _seconds(2.2)
	await _shot("g06_buy_the_spoon")
	GameSession.upgrades.request_buy(&"tool_spoon")
	await _seconds(3.4)
	await _shot("g07_new_tool_hint")
	await _seconds(2.0)


func _find() -> void:
	await _at_mound()
	GameSession.inventory.host_add_ice(Net.local_peer_id(), 60.0)
	GameSession.economy.request_sell()
	GameSession.upgrades.host_unlock(&"tool_spoon")
	var index: int = PitMounds.nearest(GameSession.pit.mounds, GameSession.pit.config.camp_center)
	var c: Vector3 = _terrain.to_global(GameSession.pit.mounds[index].get_center())
	var find: Specimen = null
	for f: Specimen in GameSession.specimen.finds:
		if find == null or f.global_position.distance_to(c) < find.global_position.distance_to(c):
			find = f
	var middle: Vector3 = _terrain.to_global(find.bounds().get_center())
	var from: Vector3 = _player.global_position + Vector3.UP * 1.4
	var way: Vector3 = (middle - from).normalized()
	for i: int in 9:  # open the mound toward the find
		_carve(middle - way * (0.45 + 0.17 * i), 0.42, i)
	_look = middle
	Input.action_press(InputActions.MOVE_FORWARD)
	await _seconds(1.0)
	Input.action_release(InputActions.MOVE_FORWARD)
	_terrain.rebuild_all_now()
	await _film()
	for i: int in 10:
		_carve(middle + Vector3(cos(i * 1.7) * 0.3, 0.12 + 0.03 * i, sin(i * 1.7) * 0.3), 0.2, 40 + i)
		await _seconds(0.25)
	await _seconds(2.0)
	await _shot("g08_first_find_hint")
	await _seconds(3.0)
	_console.execute("specimen_reveal 100")
	await _seconds(3.4)
	await _shot("g09_find_freed")
	await _seconds(3.5)


func _night() -> void:
	GameSession.inventory.host_add_ice(Net.local_peer_id(), 60.0)
	GameSession.economy.request_sell()
	for id: StringName in [&"tool_spoon", &"tool_chisel"]:
		GameSession.upgrades.host_unlock(id)
	GameSession.collection.host_collect(&"bone")
	var tent: Vector3 = _site.spot(&"tent")
	_player.teleport_to(Vector3(3.4, 0.4, 4.6))
	_look = tent + Vector3.UP * 0.9
	GameSession.day_night.request_set_time(GameSession.day_night.config.day_seconds - 63.0)
	(_level.get_node("Hazards") as PitSiteHazards).cold.set_warmth(48.0)
	await _seconds(1.0)
	await _film()
	await _seconds(4.5)
	(_level.get_node("Hazards") as PitSiteHazards).cold.set_warmth(48.0)
	await _seconds(0.4)
	await _shot("g10_first_night")
	await _seconds(2.0)


# The player and the bear at the mound, the first goal done.
func _at_mound() -> void:
	var sign: Vector3 = _site.spot(&"mound")
	var out: Vector3 = Vector3(sign.x, 0.0, sign.z).normalized()
	_player.teleport_to(sign + out * 0.1 - out.cross(Vector3.UP) * 1.1 + Vector3.UP * 0.1)
	_look = sign + out * 2.0 + Vector3.UP * 0.6
	await _seconds(5.0)


# Walks after the bear until it has stopped at the mound.
func _follow(bear: PolarBear, seconds: float) -> void:
	var left: float = seconds
	while left > 0.0:
		left -= tree.root.get_process_delta_time()
		_look = bear.global_position + Vector3.UP * 1.2
		var far: float = _player.global_position.distance_to(bear.global_position)
		if far > 3.4:
			Input.action_press(InputActions.MOVE_FORWARD, 0.8)
		elif far < 2.9:
			Input.action_release(InputActions.MOVE_FORWARD)
		await tree.process_frame


func _carve(at: Vector3, radius: float, seed: int) -> void:
	GameSession.ice.host_carve_exact(CarveOp.create(_terrain.to_local(at), radius, 0.1, seed, 0.0, 0.0))


# Turns the player's head smoothly toward _look.
func _turn_head() -> void:
	if not _look.is_finite() or not is_instance_valid(_player):
		return
	var to: Vector3 = _look - _player.camera.global_position
	var share: float = 1.0 - exp(-5.0 * tree.root.get_process_delta_time())
	_player.rotation.y = lerp_angle(_player.rotation.y, atan2(-to.x, -to.z), share)
	_player.head.rotation.x = lerp_angle(_player.head.rotation.x, atan2(to.y, Vector2(to.x, to.z).length()), share)


func _seconds(seconds: float) -> void:
	await tree.create_timer(seconds).timeout


func _frames(n: int) -> void:
	for i: int in n:
		await tree.process_frame


func _shot(name: String) -> void:
	if _filming:
		return
	RenderingServer.render_loop_enabled = true
	await _frames(6)
	await RenderingServer.frame_post_draw
	tree.root.get_texture().get_image().save_png(_out.path_join(name + ".png"))
	print("saved ", name)
	RenderingServer.render_loop_enabled = false
