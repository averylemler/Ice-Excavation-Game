extends TestCase
## Open-pit ice data (features/pit/): sparse storage, hardness, value, saving.

const CONFIG: PitConfig = preload("res://data/pit/pit_config.tres")


func _pit() -> PitVolume:
	var v: PitVolume = PitVolume.new()
	v.setup(CONFIG)
	return v


func test_untouched_pit_stores_nothing() -> void:
	var v: PitVolume = _pit()
	check_eq(v.changed_chunks().size(), 0, "no chunk stored before digging")
	check(v.sample(Vector3(5.0, v.surface_y - 1.0, 5.0)) < 0.0, "ice below the surface")
	check(v.sample(Vector3(5.0, v.surface_y + 0.1, 5.0)) > 0.0, "air above it")


func test_carve_top_layer_with_toothpick() -> void:
	var v: PitVolume = _pit()
	var op: CarveOp = CarveOp.create(Vector3(5.0, v.surface_y, 5.0), 0.2, 0.0, 1)
	op.tier = 1
	var result: IceCarveResult = v.carve(op, 3.0, 3)
	var half_sphere: float = 2.0 / 3.0 * PI * 0.2 * 0.2 * 0.2 * 1000.0
	check_near(result.total_litres(), half_sphere, half_sphere * 0.12, "half a sphere of top ice")
	check_near(result.value_litres, result.total_litres(), 0.01, "top layer is worth x1")
	check(v.changed_chunks().size() >= 1, "touched chunks stored")
	check(v.sample(Vector3(5.0, v.surface_y - 0.1, 5.0)) > 0.0, "hole is air")


func test_hard_layer_needs_better_tool() -> void:
	var v: PitVolume = _pit()
	var y: float = CONFIG.layer_top(1) - 1.0  # inside layer 2
	var weak: CarveOp = CarveOp.create(Vector3(8.0, y, 8.0), 0.2, 0.0, 2)
	weak.tier = 1
	var r1: IceCarveResult = v.carve(weak, 3.0, 3)
	check_near(r1.total_litres(), 0.0, 0.001, "toothpick bounces off glacier ice")
	check(r1.blocked_points > 0, "reported as blocked")
	var strong: CarveOp = CarveOp.from_dict(weak.to_dict())
	strong.tier = CONFIG.layers[1].min_tool_tier
	var r2: IceCarveResult = v.carve(strong, 3.0, 3)
	check(r2.total_litres() > 1.0, "the right tool cuts it")
	check_near(r2.value_litres, r2.total_litres() * CONFIG.layers[1].value_multiplier, 0.5, "layer 2 ice worth more")


func test_soft_zone_near_find_lets_any_tool_cut() -> void:
	var v: PitVolume = _pit()
	var y: float = CONFIG.layer_top(2) - 1.0
	v.rules.soft_boxes = [AABB(Vector3(9.5, y - 0.5, 9.5), Vector3.ONE)]
	var op: CarveOp = CarveOp.create(Vector3(10.0, y, 10.0), 0.1, 0.0, 3)
	op.tier = 1
	check(v.carve(op, 3.0, 3).total_litres() > 0.1, "toothpick works right next to a find")


func test_walls_floor_and_posts_never_cut() -> void:
	var v: PitVolume = _pit()
	var wall: IceCarveResult = v.subtract_shape(Vector3(0.0, 5.0, 10.0), 0.3,
		func(p: Vector3) -> float: return p.distance_to(Vector3(0.0, 5.0, 10.0)) - 0.25)
	check(wall.blocked_points > 0, "wall skin protected")
	check(v.sample(Vector3(0.0, 5.0, 10.0)) < 0.0, "wall point still ice")
	var post: Vector2 = CONFIG.post_positions()[0]
	var p3: Vector3 = Vector3(post.x, 5.0, post.y)
	v.subtract_shape(p3, 0.5, func(p: Vector3) -> float: return p.distance_to(p3) - 0.45)
	check(v.sample(p3) < 0.0, "camp post stays")


func test_dug_out_chunk_shrinks_to_marker() -> void:
	var v: PitVolume = _pit()
	var c: float = v.chunk_cells * v.cell_size
	var key: Vector3i = Vector3i(4, 7, 4)
	var center: Vector3 = (Vector3(key) + Vector3.ONE * 0.5) * c
	v.subtract_shape(center, c * 1.2, func(p: Vector3) -> float:
		return maxf(maxf(absf(p.x - center.x), absf(p.y - center.y)), absf(p.z - center.z)) - c)
	check(v.chunk_data().has(key) and v.chunk_data()[key].is_empty(), "fully dug chunk keeps no numbers")
	check(v.memory_mb() < 1.0, "memory stays small (%.2f MB)" % v.memory_mb())


func test_save_round_trip_and_determinism() -> void:
	var a: PitVolume = _pit()
	var b: PitVolume = _pit()
	for i: int in 20:
		var op: CarveOp = CarveOp.create(Vector3(6.0 + i * 0.1, a.surface_y - i * 0.05, 7.0), 0.15, 0.3, 50 + i)
		op.tier = 1
		a.carve(op, 3.0, 3)
		b.carve(CarveOp.from_dict(op.to_dict()), 3.0, 3)
	var bytes: PackedByteArray = PitVolumeCodec.encode(a)
	check(bytes == PitVolumeCodec.encode(b), "same ops give identical ice on every PC")
	var c: PitVolume = _pit()
	check(PitVolumeCodec.decode(c, bytes), "bytes load")
	check(PitVolumeCodec.encode(c) == bytes, "loaded ice identical")
	check(not PitVolumeCodec.decode(c, bytes.slice(0, 20)), "damaged bytes refused")
