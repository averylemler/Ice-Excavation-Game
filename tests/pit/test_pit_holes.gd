extends TestCase
## Avery's playtest (BUGS B-007): spots in a toothpick-dug patch were see-through
## and could not be dug. Rays from above, at a few angles, must all hit ice.


func test_toothpick_patch_has_no_holes() -> void:
	SaveService.save_dir = "user://test_saves"
	var level: Node3D = (load("res://levels/pit_site.tscn") as PackedScene).instantiate() as Node3D
	tree.root.add_child(level)
	await wait_frames(3)
	GameSession.pit.host_start_pit(4242)
	await wait_frames(5)
	var terrain: PitTerrain = GameSession.ice.block as PitTerrain
	var sy: float = terrain.surface_y()
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 3
	for i: int in 250:
		GameSession.inventory.host_remove_ice(1, 99999.0)
		GameSession.ice._last_swing_msec.clear()
		var x: float = 22.52 + rng.randf_range(-0.35, 0.35)
		var z: float = 22.52 + rng.randf_range(-0.35, 0.35)
		var y: float = terrain.floor_height(x, z, sy) + 0.01
		GameSession.ice.request_carve(terrain.to_global(Vector3(x, y, z)), Vector3.DOWN, &"toothpick")
	terrain.rebuild_all_now()
	await wait_frames(5)
	var space: PhysicsDirectSpaceState3D = level.get_world_3d().direct_space_state
	var dirs: Array[Vector3] = [Vector3.DOWN, Vector3(0.5, -1.0, 0.3).normalized(), Vector3(-0.4, -1.0, -0.5).normalized()]
	var misses: int = 0
	var rays: int = 0
	# Start off the 6 cm grid: a ray exactly along a grid line can slip between
	# two triangles that share an edge (physics precision, not a hole).
	var x: float = 21.8213
	while x < 23.22:
		var z: float = 21.8207
		while z < 23.22:
			for dir: Vector3 in dirs:
				var from: Vector3 = terrain.to_global(Vector3(x, sy + 1.0, z))
				var hit: Dictionary = space.intersect_ray(
						PhysicsRayQueryParameters3D.create(from, from + dir * 4.0, PhysicsLayers.ICE))
				var at: Vector3 = hit.get("position", Vector3.ZERO)
				rays += 1
				if hit.is_empty() or terrain.to_local(at).y < sy - 1.0:
					misses += 1
			z += 0.02
		x += 0.02
	check_eq(misses, 0, "rays (of %d) that went through a hole in the dug ice" % rays)
	SaveService.delete_save()
	level.queue_free()
	await wait_frames(2)


func test_rough_trench_walls_have_no_cracks() -> void:
	# Avery still saw a few see-through spots (round 3). Dig a trench with a
	# big brush, then chip its walls sideways and its floor with mixed small
	# brushes, like a player working along a wall. Rays from above at steep
	# and shallow angles, over the trench and its rim, must all stop at ice.
	SaveService.save_dir = "user://test_saves"
	var level: Node3D = (load("res://levels/pit_site.tscn") as PackedScene).instantiate() as Node3D
	tree.root.add_child(level)
	await wait_frames(3)
	GameSession.pit.host_start_pit(4242)
	var terrain: PitTerrain = GameSession.ice.block as PitTerrain
	var sy: float = terrain.surface_y()
	var seed: int = 1
	for x: int in 16:
		for y: int in 10:
			for z: int in 6:
				GameSession.ice.host_carve_exact(CarveOp.create(Vector3(21.52 + x * 0.1, sy - y * 0.1, 21.52 + z * 0.1), 0.15, 0.3, seed, 0.0, 0.0))
				seed += 1
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 11
	for i: int in 500:
		var side: int = rng.randi_range(0, 2)
		var at: Vector3 = Vector3(rng.randf_range(21.52, 23.02), sy - rng.randf_range(0.1, 0.9), 21.37 + rng.randf_range(-0.1, 0.05))
		if side == 1:
			at.z = 22.17 + rng.randf_range(-0.05, 0.1)
		elif side == 2:
			at = Vector3(rng.randf_range(21.52, 23.02), sy - 1.0 + rng.randf_range(-0.1, 0.05), rng.randf_range(21.52, 22.02))
		var radius: float = [0.04, 0.06, 0.09, 0.13][rng.randi_range(0, 3)]
		GameSession.ice.host_carve_exact(CarveOp.create(at, radius, rng.randf_range(0.1, 0.4), seed, 0.0, 0.0))
		seed += 1
	terrain.rebuild_all_now()
	await wait_frames(3)
	var space: PhysicsDirectSpaceState3D = level.get_world_3d().direct_space_state
	var dirs: Array[Vector3] = [Vector3.DOWN, Vector3(0.7, -1.0, 0.2).normalized(),
			Vector3(0.2, -0.5, 1.0).normalized(), Vector3(-1.0, -0.4, 0.1).normalized()]
	var rays: int = 0
	var misses: int = 0
	var x: float = 21.1213
	while x < 23.42:
		var z: float = 21.1207
		while z < 22.52:
			for dir: Vector3 in dirs:
				var from: Vector3 = terrain.to_global(Vector3(x, sy + 0.8, z))
				var hit: Dictionary = space.intersect_ray(
						PhysicsRayQueryParameters3D.create(from, from + dir * 5.0, PhysicsLayers.ICE))
				rays += 1
				var at: Vector3 = hit.get("position", Vector3.ZERO)
				if hit.is_empty() or terrain.to_local(at).y < sy - 1.5:
					misses += 1
			z += 0.025
		x += 0.025
	check_eq(misses, 0, "rays (of %d) that slipped through a crack in the trench" % rays)
	SaveService.delete_save()
	level.queue_free()
	await wait_frames(2)
