extends TestCase
## Speed checks for digging next to a find (BUGS B-006: the sabre-tooth level
## got almost unplayable). Thresholds are generous so a slow machine passes;
## before the B-006 fix the walking check took 5 to 14 ms.

var level: Node3D = null
var player: PlayerController = null


func before_each() -> void:
	SaveService.save_dir = "user://test_saves"
	SaveService.delete_save()
	level = (load("res://levels/dig_site.tscn") as PackedScene).instantiate() as Node3D
	tree.root.add_child(level)
	await wait_frames(3)
	player = level.find_child("1", true, false) as PlayerController
	GameSession.progression.host_unlock_all()
	GameSession.progression.request_start_level(GameSession.progression.index_of(&"sabre_tooth_cat"))
	await wait_frames(3)


func after_each() -> void:
	Input.action_release(InputActions.MOVE_FORWARD)
	SaveService.delete_save()
	level.queue_free()
	await wait_frames(2)


func test_player_walks_on_the_coarse_ice_collision() -> void:
	# The detailed ice collision made every step next to a find slow (B-006).
	check((player.collision_mask & PhysicsLayers.ICE_WALK) != 0, "player collides with the coarse walk layer")
	check((player.collision_mask & PhysicsLayers.ICE) == 0, "but not with the detailed tool-aiming layer")


func test_walking_against_dug_ice_next_to_the_find_is_fast() -> void:
	# Dig a rough trench into the front of the block toward the cat.
	var seed: int = 1
	for x: float in [1.35, 1.5, 1.65]:
		for y: float in [0.3, 0.6, 0.9, 1.2]:
			for z: float in [2.0, 1.85, 1.7, 1.55]:
				GameSession.ice.host_carve_exact(CarveOp.create(Vector3(x, y, z), 0.25, 0.3, seed))
				seed += 1
	GameSession.ice.block.rebuild_all_now()
	await wait_frames(5)
	player.teleport_to(GameSession.ice.block.to_global(Vector3(1.5, 0.05, 1.9)))
	player.rotation = Vector3.ZERO  # face -Z, into the trench wall
	await wait_frames(10)
	Input.action_press(InputActions.MOVE_FORWARD)
	var samples: PackedFloat32Array = PackedFloat32Array()
	for i: int in 90:
		await tree.physics_frame
		samples.append(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0)
	Input.action_release(InputActions.MOVE_FORWARD)
	samples.sort()
	var median: float = samples[samples.size() / 2]  # median: ignores hiccups from other work
	Log.info(&"debug", "physics step pressed into ice: %.2f ms (median)" % median)
	check(median < 5.0, "physics step while pressing into the ice: median %.2f ms (limit 5; was 5 to 14 before B-006)" % median)


func test_power_chisel_chips_next_to_the_find_are_fast() -> void:
	(level.get_node("%CheatConsole") as CheatConsole).execute("unlock_tools")
	var block: IceBlock = GameSession.ice.block as IceBlock
	var spec: Specimen = GameSession.specimen.specimen
	var pts: PackedVector3Array = spec.probe_positions_block()
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 3
	var sum: float = 0.0
	for n: int in 30:
		var target: Vector3 = pts[rng.randi() % pts.size()]
		var dir: Vector3 = (target - spec.position).normalized()
		GameSession.economy.request_sell()
		GameSession.ice._last_swing_msec.clear()
		var t0: int = Time.get_ticks_usec()
		GameSession.ice.request_carve(block.to_global(target + dir * 0.08), block.global_basis * (-dir), &"power_chisel")
		sum += (Time.get_ticks_usec() - t0) / 1000.0
	var avg: float = sum / 30.0
	check(avg < 8.0, "a power chisel chip next to the cat takes %.2f ms on average (limit 8)" % avg)
