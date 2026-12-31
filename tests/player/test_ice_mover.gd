extends TestCase
## Moving where ice is close (IceMover, BUGS B-052): cheap next to a dug-out
## find, never into or through the ice, and it still walks, stands and lands
## like move_and_slide() does.

const FIND: String = "res://data/specimens/dinosaur_skull.tres"
const WIDTH: float = 9.0

var terrain: PitTerrain = null
var find: Specimen = null
var player: PlayerController = null
var _seed: int = 1


# A small pit with one find in it: no camp, no services, quick to build.
func before_each() -> void:
	var config: PitConfig = (load("res://data/pit/pit_config.tres") as PitConfig).duplicate(true) as PitConfig
	config.size_xz = Vector2.ONE * WIDTH
	config.camp_center = Vector2(-50.0, -50.0)
	config.outline_radius = 40.0
	config.layers = config.layers.slice(0, 2)
	terrain = PitTerrain.new()
	terrain.config = config
	terrain.ice_config = load("res://data/ice_config.tres") as IceConfig
	terrain.material = (load("res://features/ice/ice_material.tres") as Material).duplicate() as Material
	tree.root.add_child(terrain)
	terrain.build()
	var def: SpecimenDefinition = load(FIND) as SpecimenDefinition
	find = def.scene.instantiate() as Specimen
	terrain.add_child(find)
	find.position = Vector3(WIDTH * 0.5, terrain.surface_y() - 3.0, WIDTH * 0.5)
	find.setup(def)
	for part: Dictionary in find.cavity_parts():
		terrain.subtract_shape(part["center"] as Vector3, Vector3.ONE * (part["reach"] as float), part["distance"] as Callable)
	player = (load("res://features/player/player.tscn") as PackedScene).instantiate() as PlayerController
	player.name = "1"
	tree.root.add_child(player)
	player.set_physics_process(false)  # the tests step it by hand


func after_each() -> void:
	Input.action_release(InputActions.MOVE_FORWARD)
	Input.action_release(InputActions.JUMP)
	player.queue_free()
	terrain.queue_free()
	await wait_frames(2)


# Steps the player `ticks` times; returns the ms each step took.
func _step(ticks: int) -> PackedFloat32Array:
	var times: PackedFloat32Array = PackedFloat32Array()
	for i: int in ticks:
		await tree.physics_frame
		var t0: int = Time.get_ticks_usec()
		player._physics_process(1.0 / 60.0)
		times.append((Time.get_ticks_usec() - t0) / 1000.0)
	return times


func _chip(at: Vector3, radius: float) -> void:
	terrain.carve(CarveOp.create(at, radius, 0.25, _seed, 0.0, 0.0))
	_seed += 1


# Uncovers the +X half of the find and digs a rough pocket to stand in beside it.
func _dig_pocket() -> void:
	var box: AABB = find.bounds()
	var probes: PackedVector3Array = find.probe_positions_block()
	for i: int in range(0, probes.size(), 3):
		if probes[i].x > box.get_center().x:
			_chip(probes[i], 0.3)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 1
	for i: int in 280:
		_chip(Vector3(box.end.x + rng.randf_range(0.0, 1.5), box.position.y + 0.1 + 0.3 * (i % 7),
				box.get_center().z + rng.randf_range(-0.9, 0.9)), 0.3)
	terrain.rebuild_all_now()


# How deep the player's body overlaps anything solid (m).
func _overlap() -> float:
	var body: CollisionShape3D = player.get_node("Collision") as CollisionShape3D
	var query: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	query.shape = body.shape
	query.transform = body.global_transform
	query.collision_mask = player.collision_mask
	query.exclude = [player.get_rid()]
	var pairs: Array[Vector3] = player.get_world_3d().direct_space_state.collide_shape(query, 32)
	var deepest: float = 0.0
	for i: int in range(0, pairs.size(), 2):
		deepest = maxf(deepest, pairs[i].distance_to(pairs[i + 1]))
	return deepest


func test_walking_beside_a_dug_out_find_is_cheap_and_stays_out_of_the_ice() -> void:
	_dig_pocket()
	await tree.physics_frame
	var box: AABB = find.bounds()
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 4
	var times: PackedFloat32Array = PackedFloat32Array()
	var starts: int = 0
	var deepest: float = 0.0
	var in_ice: int = 0
	for attempt: int in 600:
		if starts >= 8:
			break
		var at: Vector3 = Vector3(box.end.x + rng.randf_range(0.0, 1.4), box.position.y + rng.randf_range(0.0, 0.8),
				box.get_center().z + rng.randf_range(-0.8, 0.8))
		player.teleport_to(terrain.to_global(at))
		if terrain.sample(at + Vector3.UP * 0.9) < 0.0 or _overlap() > 0.003:
			continue  # no room to stand here
		starts += 1
		Input.action_press(InputActions.MOVE_FORWARD)
		for turn: int in 4:
			player.rotation.y = rng.randf() * TAU
			if turn == 2:
				Input.action_press(InputActions.JUMP)
			times.append_array(await _step(25))
			Input.action_release(InputActions.JUMP)
			if terrain.sample(terrain.to_local(player.global_position) + Vector3.UP * 0.9) < -0.03:
				in_ice += 1
		if not player.is_climbing():
			deepest = maxf(deepest, _overlap())
	check(starts >= 5, "found places to stand beside the find (%d)" % starts)
	times.sort()
	var median: float = times[times.size() / 2]
	var p90: float = times[times.size() * 9 / 10]
	Log.info(&"debug", "player physics step beside a find: %.2f ms median, %.2f ms p90, %.2f ms worst" % [
			median, p90, times[times.size() - 1]])
	# Was 5 to 9 ms median, 15 to 20 ms p90 before IceMover.
	check(median < 1.5, "median step beside a find %.2f ms (limit 1.5)" % median)
	check(p90 < 5.0, "p90 step beside a find %.2f ms (limit 5, shared CPU)" % p90)
	check_eq(in_ice, 0, "times the body's middle ended up inside the ice")
	check(deepest < 0.02, "deepest overlap with ice or find %.3f m" % deepest)


func test_a_fast_fall_lands_on_the_ice() -> void:
	terrain.rebuild_all_now()
	for speed: float in [5.0, 20.0, 60.0]:
		player.teleport_to(terrain.to_global(Vector3(2.0, terrain.surface_y() + 3.0, 2.0)))
		player.velocity = Vector3.DOWN * speed
		await _step(60)
		check_near(player.global_position.y, terrain.to_global(Vector3.UP * terrain.surface_y()).y, 0.03,
				"feet on the ice after falling at %.0f m/s" % speed)
		check(player.is_on_ground(), "standing after falling at %.0f m/s" % speed)


func test_walks_at_full_speed_and_stands_still_on_a_slope() -> void:
	# A shallow bowl: its sides are gentle slopes.
	var top: float = terrain.surface_y()
	terrain.carve(CarveOp.create(Vector3(2.5, top + 3.0, 2.5), 3.6, 0.0, 5, 0.0, 0.0))
	terrain.rebuild_all_now()
	player.teleport_to(terrain.to_global(Vector3(7.5, top + 0.02, 7.5)))
	await _step(10)
	var from: Vector3 = player.global_position
	Input.action_press(InputActions.MOVE_FORWARD)  # towards -Z over flat ice
	await _step(60)
	Input.action_release(InputActions.MOVE_FORWARD)
	check_near(from.z - player.global_position.z, player.config.walk_speed, 0.4, "metres walked in 1 s")
	player.teleport_to(terrain.to_global(Vector3(3.6, top + 0.1, 2.5)))
	await _step(40)
	var rest: Vector3 = player.global_position
	check(player.is_on_ground(), "stands on the slope")
	await _step(120)
	check(rest.distance_to(player.global_position) < 0.02, "doesn't creep down the slope (%.3f m in 2 s)" % [
			rest.distance_to(player.global_position)])
