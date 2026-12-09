extends TestCase
## Speed and memory checks for the open pit (Avery had serious lag before, see
## BUGS B-001 and B-006). Thresholds are generous so a slow machine passes;
## the printed numbers are what to compare between versions.

const SEED: int = 777

var level: Node3D = null
var terrain: PitTerrain = null
var player: PlayerController = null


func before_each() -> void:
	SaveService.save_dir = "user://test_saves"
	level = (load("res://levels/pit_site.tscn") as PackedScene).instantiate() as Node3D
	tree.root.add_child(level)
	await wait_frames(3)
	GameSession.pit.host_start_pit(SEED)
	terrain = GameSession.ice.block as PitTerrain
	# A new pit meshes its buried finds in the background; finish that first
	# so these numbers are about digging, not about the pit being made.
	var t0: int = Time.get_ticks_msec()
	terrain.rebuild_all_now()
	Log.info(&"debug", "background meshing of a new pit, done all at once: %d ms" % (Time.get_ticks_msec() - t0))
	player = level.find_child("1", true, false) as PlayerController
	(level.get_node("%CheatConsole") as CheatConsole).execute("unlock_tools")
	await wait_frames(2)


func after_each() -> void:
	Input.action_release(InputActions.MOVE_FORWARD)
	SaveService.delete_save()
	level.queue_free()
	await wait_frames(2)


# Average main-thread ms of n swings of `tool` going down into the top layer.
func _swing_cost(tool: StringName, n: int, at: Vector2, aim: Vector3 = Vector3.DOWN) -> float:
	var sum: float = 0.0
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 11
	for i: int in n:
		GameSession.economy.request_sell()
		GameSession.inventory.host_remove_ice(1, 99999.0)
		GameSession.ice._last_swing_msec.clear()
		var x: float = at.x + rng.randf_range(-0.8, 0.8)
		var z: float = at.y + rng.randf_range(-0.8, 0.8)
		var y: float = terrain.floor_height(x, z, terrain.surface_y()) + 0.02
		var t0: int = Time.get_ticks_usec()
		GameSession.ice.request_carve(terrain.to_global(Vector3(x, y, z)), aim, tool)
		sum += (Time.get_ticks_usec() - t0) / 1000.0
	return sum / n


func test_chips_are_fast_on_the_main_thread() -> void:
	var results: PackedStringArray = PackedStringArray()
	var spots: Array[Vector2] = [Vector2(4, 4), Vector2(8, 4), Vector2(12, 4), Vector2(4, 8),
			Vector2(8, 8), Vector2(12, 8), Vector2(4, 12)]
	var tools: Array[StringName] = [&"toothpick", &"ice_pick", &"jackhammer", &"plasma_cutter",
			&"ice_auger", &"thermal_lance", &"mining_laser"]
	var big: Array[StringName] = [&"plasma_cutter", &"thermal_lance", &"mining_laser"]
	for i: int in tools.size():
		var avg: float = _swing_cost(tools[i], 20, spots[i])
		results.append("%s %.2f ms" % [tools[i], avg])
		var limit: float = 25.0 if tools[i] in big else 10.0
		check(avg < limit, "%s chip takes %.2f ms on the main thread (limit %.0f)" % [tools[i], avg, limit])
	# Beams aimed diagonally cut the biggest box (DECISIONS "Late-game tools and beams").
	var diagonal: Vector3 = Vector3(1, -1, 1).normalized()
	for beam: StringName in [&"thermal_lance", &"mining_laser"]:
		var cost: float = _swing_cost(beam, 20, Vector2(12, 12), diagonal)
		results.append("%s diagonal %.2f ms" % [beam, cost])
		check(cost < 25.0, "%s diagonal beam takes %.2f ms on the main thread (limit 25)" % [beam, cost])
	Log.info(&"debug", "pit chip cost: %s" % ", ".join(results))


func test_frames_stay_smooth_while_meshing() -> void:
	var worst: float = 0.0
	for frame: int in 60:
		_swing_cost(&"jackhammer", 1, Vector2(20, 22))
		var t0: int = Time.get_ticks_usec()
		await tree.process_frame
		worst = maxf(worst, (Time.get_ticks_usec() - t0) / 1000.0)
	var t_stop: int = Time.get_ticks_msec()
	while terrain.pending_rebuilds() > 0 and Time.get_ticks_msec() - t_stop < 3000:
		await tree.process_frame
	var catch_up: int = Time.get_ticks_msec() - t_stop
	Log.info(&"debug", "worst frame while jackhammering: %.1f ms, meshes caught up %d ms after the last chip; %s" % [
			worst, catch_up, " | ".join(terrain.debug_lines())])
	check(terrain.pending_rebuilds() == 0, "all chunks caught up within 3 s (took %d ms)" % catch_up)
	check(worst < 60.0, "worst frame %.1f ms while digging (limit 60, headless)" % worst)


func test_big_dig_memory_and_save_size() -> void:
	# Clear a 6 x 6 m area 3 m deep with big exact chips (like hours of digging).
	var seed: int = 1
	var x: float = 2.0
	while x < 8.0:
		var z: float = 2.0
		while z < 8.0:
			var y: float = terrain.surface_y()
			while y > terrain.surface_y() - 3.0:
				GameSession.ice.host_carve_exact(CarveOp.create(Vector3(x, y, z), 0.6, 0.0, seed, 0.0, 0.0))
				seed += 1
				y -= 0.5
			z += 0.5
		x += 0.5
	terrain.rebuild_all_now()
	var bytes: int = terrain.to_bytes().size()
	var mb: float = terrain.volume.memory_mb()
	Log.info(&"debug", "after a 108 m3 dig: %.1f MB of ice data, save %d KB; %s" % [mb, bytes / 1024, " | ".join(terrain.debug_lines())])
	check(mb < 40.0, "ice data %.1f MB (limit 40)" % mb)
	check(bytes < 4 * 1024 * 1024, "saved ice %d KB (limit 4 MB)" % (bytes / 1024))


func test_walking_in_a_dug_pit_is_fast() -> void:
	(level.get_node("%CheatConsole") as CheatConsole).execute("pit_shaft 2")
	var seed: int = 9
	# A trench open to the sky (1.2 m wide, 2 m deep) so the player fits in it.
	for i: int in 12:
		for depth: float in [1.5, 1.0, 0.5, 0.0]:
			GameSession.ice.host_carve_exact(CarveOp.create(Vector3(22.0 + i * 0.3, terrain.surface_y() - depth, 22.0), 0.6, 0.3, seed))
			seed += 1
	terrain.rebuild_all_now()
	player.teleport_to(terrain.to_global(Vector3(22.0, terrain.surface_y() - 1.9, 22.0)))
	player.rotation = Vector3(0.0, PI * 0.5, 0.0)
	# Time the player's own physics step: the engine's physics monitor also
	# counts whatever the test runner does in that frame, so it is too noisy.
	player.set_physics_process(false)
	Input.action_press(InputActions.MOVE_FORWARD)
	var samples: PackedFloat32Array = PackedFloat32Array()
	for i: int in 90:
		await tree.physics_frame
		var t0: int = Time.get_ticks_usec()
		player._physics_process(1.0 / 60.0)
		samples.append((Time.get_ticks_usec() - t0) / 1000.0)
	Input.action_release(InputActions.MOVE_FORWARD)
	player.set_physics_process(true)
	samples.sort()
	var median: float = samples[samples.size() / 2]
	var p90: float = samples[samples.size() * 9 / 10]
	Log.info(&"debug", "player physics step walking in a dug trench: %.2f ms median, %.2f ms p90" % [median, p90])
	check(median < 3.0, "player physics step in the pit: median %.2f ms (limit 3)" % median)
	check(p90 < 10.0, "player physics step in the pit: p90 %.2f ms (limit 10, shared CPU)" % p90)
