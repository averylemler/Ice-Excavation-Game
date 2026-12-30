extends TestCase
## Sound in the real pit level: digging, walking, selling, machines and bears
## each start the sound they should. One pit for all of it: building one takes
## most of the test's time.

var level: Node3D = null
var terrain: PitTerrain = null
var player: PlayerController = null


func before_each() -> void:
	SaveService.save_dir = "user://test_saves"
	SaveService.delete_save()
	level = (load("res://levels/pit_site.tscn") as PackedScene).instantiate() as Node3D
	tree.root.add_child(level)
	await wait_frames(3)
	GameSession.pit.host_start_pit(4242)
	terrain = GameSession.ice.block as PitTerrain
	await wait_frames(2)
	await wait_for_loading_screen(level)  # the ice you walk on is rebuilt until then
	player = level.get_node("Players").get_child(0) as PlayerController


func after_each() -> void:
	SaveService.delete_save()
	level.queue_free()
	await wait_frames(2)


func test_everything_in_the_level_is_heard() -> void:
	for part: Callable in [_check_selling_buying_and_finds, _check_steps_match_the_ground, _check_digging_and_breaking_ice,
			_check_robot_hums_and_fires, _check_a_bear_walks_and_says_hello]:
		Sfx.counts.clear()
		Sfx._last_msec.clear()
		await part.call()


# A spot on open ice, away from the camp deck (pit space, on the surface).
func _on_ice() -> Vector3:
	var camp: Rect2 = GameSession.pit.config.camp_rect()
	return Vector3(camp.end.x + 3.0, terrain.surface_y(), camp.get_center().y)


func _count(id: StringName) -> int:
	return Sfx.counts.get(id, 0)


func _check_digging_and_breaking_ice() -> void:
	var at: Vector3 = terrain.to_global(_on_ice())
	player.teleport_to(at + Vector3.UP * 0.2)
	await wait_frames(2)
	var tool: ToolDefinition = player.tool_user.tool
	GameSession.ice._last_swing_msec.clear()
	GameSession.ice.request_carve(at, Vector3.DOWN, tool.id)
	check_eq(_count(tool.hit_sound), 1, "a hit with the %s is heard" % tool.id)
	var op: CarveOp = CarveOp.create(terrain.to_local(at), 0.2, 0.0, 1, 0.0, 0.0)
	var result: IceCarveResult = IceCarveResult.new()
	result.loose_litres = 40.0
	GameSession.ice.carve_applied.emit(op, result, 0)
	check_eq(_count(&"ice_crack"), 1, "a big piece breaking off cracks")


func _check_steps_match_the_ground() -> void:
	player.set_physics_process(false)
	var steps: Footsteps = (level.get_node("Audio") as PitSiteAudio).steps
	steps.set_physics_process(false)
	var spawn: Vector3 = player.global_position
	await _walk(steps, Vector3(spawn.x, GameSession.pit.config.deck_height, spawn.z))
	check(_count(&"step_wood") > 0, "wood on the deck (%s)" % Sfx.counts)
	await _walk(steps, terrain.to_global(_on_ice()))
	check(_count(&"step_ice") > 0, "ice on the pit (%s)" % Sfx.counts)
	# A friend: 20 network updates a second instead of a smooth walk.
	Sfx.counts.clear()
	player.set_multiplayer_authority(99, false)
	await _walk(steps, terrain.to_global(_on_ice()), 3)
	player.set_multiplayer_authority(1, false)
	check(_count(&"step_ice") in [2, 3], "a friend's steps are as far apart (%s)" % Sfx.counts)
	check_eq(_count(&"land"), 0, "and they don't land from anywhere")


# Slides the player 1.8 m along +x and back at walking speed; `hold` = frames per move.
func _walk(steps: Footsteps, from: Vector3, hold: int = 1) -> void:
	for frame: int in 60:
		var i: int = frame - frame % hold
		player.global_position = from + Vector3(0.06 * (i if i < 30 else 60 - i), 0.02, 0.0)
		await tree.physics_frame
		steps._physics_process(1.0 / 60.0)


func _check_selling_buying_and_finds() -> void:
	GameSession.economy.money_changed.emit(10, 10, &"sell")
	GameSession.economy.money_changed.emit(10, 10, &"load")
	check_eq(_count(&"sell"), 1, "one cash register for one sale")
	check_eq(_count(&"bear_happy") + _count(&"bear_grunt"), 0, "and no bear over it (Avery)")
	GameSession.economy.money_changed.emit(5, -5, &"buy_upgrade")
	check_eq(_count(&"buy"), 1, "buying")
	GameSession.inventory.pack_full_warning.emit(99)
	check_eq(_count(&"pack_full"), 0, "a friend's full pack is silent")
	GameSession.inventory.host_add_ice(Net.local_peer_id(), 1.0e6)
	check(_count(&"pack_full") == 1 and _count(&"refused") == 0, "your pack fills up (%s)" % Sfx.counts)
	GameSession.inventory.host_warn_full(Net.local_peer_id())
	check_eq(_count(&"refused"), 1, "digging on with a full pack")
	GameSession.inventory.host_remove_ice(Net.local_peer_id(), 1.0e6)


func _check_robot_hums_and_fires() -> void:
	var console: CheatConsole = level.get_node("%CheatConsole") as CheatConsole
	console.execute("give_automation")
	var at: Vector3 = terrain.to_global(_on_ice())
	GameSession.robots.host_build(at)
	player.teleport_to(at + Vector3(2.0, 0.3, 0.0))
	var audio: PitSiteAudio = level.get_node("Audio") as PitSiteAudio
	await tree.create_timer(0.6).timeout
	check(audio.loops.playing().has(&"robot"), "the robot hums (%s)" % [audio.loops.playing()])
	GameSession.robots.launched.emit(0, 5.0, 0.1, at + Vector3(3.0, 0.0, 0.0))
	check_eq(_count(&"robot_launch"), 1, "thunk")
	await tree.create_timer(0.3).timeout
	check_eq(_count(&"ice_clatter"), 1, "the ice lands a moment later")


func _check_a_bear_walks_and_says_hello() -> void:
	var bear: PolarBear = PolarBear.new()
	level.add_child(bear)
	bear.pose = PolarBear.Pose.WALK
	var eye: Vector3 = player.camera.global_position
	for i: int in 30:
		bear.global_position = eye + Vector3(9.0 - 0.25 * i, -1.5, 0.0)
		await wait_frames(1)
	check(_count(&"step_bear") > 2, "heavy steps (%d)" % _count(&"step_bear"))
	check(_count(&"bear_happy") > 0, "it greets you")
	bear.queue_free()
