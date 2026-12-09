extends TestCase
## Avery got stuck in the ice a couple of times (BUGS B-017): the walk
## collision must have no slits, and a player who does end up inside the ice
## is lifted out by the stuck guard (PitStuckGuard).

var level: Node3D = null
var terrain: PitTerrain = null


func before_each() -> void:
	SaveService.save_dir = "user://test_saves"
	level = (load("res://levels/pit_site.tscn") as PackedScene).instantiate() as Node3D
	tree.root.add_child(level)
	await wait_frames(3)
	GameSession.pit.host_start_pit(559366007)  # Avery's pit
	terrain = GameSession.ice.block as PitTerrain
	await wait_frames(5)


func after_each() -> void:
	SaveService.delete_save()
	level.queue_free()
	await wait_frames(2)


func test_walk_collision_has_no_slit_where_dug_ice_meets_flat_ice() -> void:
	var sy: float = terrain.surface_y()
	var c: Vector2 = GameSession.pit.config.camp_center + Vector2(-8.0, -6.0)
	GameSession.upgrades.host_unlock(&"tool_chisel")
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 11
	for i: int in 300:
		GameSession.inventory.host_remove_ice(1, 99999.0)
		GameSession.ice._last_swing_msec.clear()
		var x: float = c.x + rng.randf_range(-0.8, 0.8)
		var z: float = c.y + rng.randf_range(-0.8, 0.8)
		var y: float = terrain.floor_height(x, z, sy) + 0.01
		GameSession.ice.request_carve(terrain.to_global(Vector3(x, y, z)), Vector3.DOWN, &"chisel")
	terrain.rebuild_all_now()
	await wait_frames(5)
	# Straight down across the whole meshed area and the flat sheet around it.
	var space: PhysicsDirectSpaceState3D = level.get_world_3d().direct_space_state
	var misses: int = 0
	var rays: int = 0
	var x: float = c.x - 3.0 + 0.0013
	while x < c.x + 3.0:
		var z: float = c.y - 3.0 + 0.0007
		while z < c.y + 3.0:
			var from: Vector3 = terrain.to_global(Vector3(x, sy + 3.0, z))  # above the mounds
			var hit: Dictionary = space.intersect_ray(
					PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 5.0, PhysicsLayers.ICE_WALK))
			rays += 1
			if hit.is_empty():
				misses += 1
				if misses % 100 == 1:
					print("MISS ", Vector2(x, z))
			z += 0.01
		x += 0.05
	check_eq(misses, 0, "rays (of %d) that found no ground to walk on" % rays)


func test_player_inside_the_ice_is_lifted_out() -> void:
	var sy: float = terrain.surface_y()
	var c: Vector2 = GameSession.pit.config.camp_center + Vector2(-8.0, -6.0)
	var player: PlayerController = level.find_child("1", true, false) as PlayerController
	player.teleport_to(terrain.to_global(Vector3(c.x, sy - 2.2, c.y)))
	await wait_frames(3)
	check(terrain.sample(terrain.to_local(player.head.global_position)) < 0.0, "eyes start in the ice")
	for i: int in 150:
		await tree.physics_frame
	var eyes: Vector3 = terrain.to_local(player.head.global_position)
	check(terrain.sample(eyes) > 0.0, "eyes are out of the ice")
	check(terrain.to_local(player.global_position).y >= sy - 0.1, "standing on the ice again")
