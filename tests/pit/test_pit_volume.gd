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
	check(v.sample(Vector3(21.0, v.surface_y - 1.0, 23.0)) < 0.0, "ice below the surface")
	check(v.sample(Vector3(21.0, v.surface_y + 0.1, 23.0)) > 0.0, "air above it")


func test_carve_top_layer_with_toothpick() -> void:
	var v: PitVolume = _pit()
	var op: CarveOp = CarveOp.create(Vector3(21.0, v.surface_y, 23.0), 0.2, 0.0, 1)
	op.tier = 1
	var result: IceCarveResult = v.carve(op, 3.0, 3)
	var half_sphere: float = 2.0 / 3.0 * PI * 0.2 * 0.2 * 0.2 * 1000.0
	check_near(result.total_litres(), half_sphere, half_sphere * 0.12, "half a sphere of top ice")
	check_near(result.value_litres, result.total_litres(), 0.01, "top layer is worth x1")
	check(v.changed_chunks().size() >= 1, "touched chunks stored")
	check(v.sample(Vector3(21.0, v.surface_y - 0.1, 23.0)) > 0.0, "hole is air")


func test_hard_layer_needs_better_tool() -> void:
	var v: PitVolume = _pit()
	var y: float = CONFIG.layer_top(1) - 1.0  # inside layer 2
	var weak: CarveOp = CarveOp.create(Vector3(22.0, y, 22.0), 0.2, 0.0, 2)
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
	v.rules.soft_boxes = [AABB(Vector3(20.5, y - 0.5, 20.5), Vector3.ONE)]
	var op: CarveOp = CarveOp.create(Vector3(21.0, y, 21.0), 0.1, 0.0, 3)
	op.tier = 1
	check(v.carve(op, 3.0, 3).total_litres() > 0.1, "toothpick works right next to a find")


func test_walls_floor_and_posts_never_cut() -> void:
	var v: PitVolume = _pit()
	# The rim is round (PitOutline) and wider down low: dig at the rim at angle 0.
	var c: Vector2 = PitOutline.centre(CONFIG)
	var at: Vector3 = Vector3(c.x + PitOutline.radius_at(CONFIG, 0.0) * CONFIG.rim_scale(5.0) - 0.03, 5.0, c.y)
	var wall: IceCarveResult = v.subtract_shape(at, Vector3.ONE * 0.3,
		func(p: Vector3) -> float: return p.distance_to(at) - 0.25)
	check(wall.blocked_points > 0, "wall skin protected")
	check(v.sample(at) < 0.0, "wall point still ice")
	var post: Vector2 = CONFIG.post_positions()[0]
	var p3: Vector3 = Vector3(post.x, 5.0, post.y)
	v.subtract_shape(p3, Vector3.ONE * 0.5, func(p: Vector3) -> float: return p.distance_to(p3) - 0.45)
	check(v.sample(p3) < 0.0, "camp post stays")


func test_dug_out_chunk_shrinks_to_marker() -> void:
	var v: PitVolume = _pit()
	var c: float = v.chunk_cells * v.cell_size
	var key: Vector3i = Vector3i(22, 7, 22)
	var center: Vector3 = (Vector3(key) + Vector3.ONE * 0.5) * c
	v.subtract_shape(center, Vector3.ONE * c * 1.2, func(p: Vector3) -> float:
		return maxf(maxf(absf(p.x - center.x), absf(p.y - center.y)), absf(p.z - center.z)) - c)
	check(v.chunk_data().has(key) and v.chunk_data()[key].is_empty(), "fully dug chunk keeps no numbers")
	check(v.memory_mb() < 1.0, "memory stays small (%.2f MB)" % v.memory_mb())


func test_save_round_trip_and_determinism() -> void:
	var a: PitVolume = _pit()
	var b: PitVolume = _pit()
	for i: int in 20:
		var op: CarveOp = CarveOp.create(Vector3(22.0 + i * 0.1, a.surface_y - i * 0.05, 12.0), 0.15, 0.3, 50 + i)
		op.tier = 1
		a.carve(op, 3.0, 3)
		b.carve(CarveOp.from_dict(op.to_dict()), 3.0, 3)
	var bytes: PackedByteArray = PitVolumeCodec.encode(a)
	check(bytes == PitVolumeCodec.encode(b), "same ops give identical ice on every PC")
	var c: PitVolume = _pit()
	check(PitVolumeCodec.decode(c, bytes), "bytes load")
	check(PitVolumeCodec.encode(c) == bytes, "loaded ice identical")
	check(not PitVolumeCodec.decode(c, bytes.slice(0, 20)), "damaged bytes refused")


func test_toothpick_scraping_leaves_no_holes() -> void:
	# Many small chips at the surface, meshed chunk by chunk like PitTerrain
	# does. Joined up, the surface must be closed away from the area's edge:
	# an edge used by only one triangle is the rim of a hole (BUGS B-007).
	var v: PitVolume = _pit()
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 3
	var centre: Vector3 = Vector3(23.04, v.surface_y, 23.04)  # on a chunk corner, to test seams
	for i: int in 250:
		var at: Vector3 = centre + Vector3(rng.randf_range(-0.4, 0.4), 0.0, rng.randf_range(-0.4, 0.4))
		at.y = v.surface_y - rng.randf_range(0.0, 0.25)
		var op: CarveOp = CarveOp.create(at, rng.randf_range(0.06, 0.12), 0.25, 50 + i)
		op.tier = 1
		v.carve(op, 3.0, 3)
	var c: int = v.chunk_cells
	var uses: Dictionary[Vector2i, int] = {}
	var ids: Dictionary[Vector3i, int] = {}
	var pos_of: Array[Vector3] = []
	for key: Vector3i in v.changed_chunks():
		var c0: Vector3i = key * c
		var region: PitRegion = v.extract(c0 - Vector3i.ONE * 2, c0 + Vector3i.ONE * (c + 2))
		var arrays: Array = IceMesher.build_region(region, c0 - (c0 - Vector3i.ONE * 2).max(Vector3i.ZERO), c)
		if arrays.is_empty():
			continue
		var pos: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var seen: Dictionary[Vector3i, bool] = {}
		for t: int in range(0, idx.size(), 3):
			var tri: Array[int] = []
			for k: int in 3:
				var q: Vector3i = Vector3i((pos[idx[t + k]] * 10000.0).round())
				if not ids.has(q):
					ids[q] = pos_of.size()
					pos_of.append(pos[idx[t + k]])
				tri.append(ids[q])
			var sorted: Array[int] = tri.duplicate()
			sorted.sort()
			if seen.has(Vector3i(sorted[0], sorted[1], sorted[2])):
				continue  # the back side of a folded triangle
			seen[Vector3i(sorted[0], sorted[1], sorted[2])] = true
			for k: int in 3:
				var e: Vector2i = Vector2i(mini(tri[k], tri[(k + 1) % 3]), maxi(tri[k], tri[(k + 1) % 3]))
				uses[e] = uses.get(e, 0) + 1
	var open: int = 0
	for e: Vector2i in uses:
		var mid: Vector3 = (pos_of[e.x] + pos_of[e.y]) * 0.5
		if absf(mid.x - centre.x) > 0.6 or absf(mid.z - centre.z) > 0.6:
			continue  # where the dug area meets untouched ice (drawn by PitSurface)
		if uses[e] % 2 == 1:
			open += 1  # (4 uses is fine: a thin pinch where two sheets meet)
	Log.info(&"debug", "pit mesh: %d open edges of %d" % [open, uses.size()])
	check_eq(open, 0, "edges on the rim of a hole in the dug area")


func test_chips_match_the_brush() -> void:
	# PitCutShape writes the brush's math out for speed (BUGS B-070). Every
	# point must come out as CarveBrush.distance() and blend_max() say.
	for length: float in [0.0, 0.9]:
		var v: PitVolume = _pit()
		var op: CarveOp = CarveOp.create(Vector3(20.0, v.surface_y - 0.4, 20.0), 0.3, 0.25, 7)
		op.length = length
		op.axis = Vector3(1, -1, 0.5).normalized()
		op.blend = 0.15
		var lo: Vector3i = Vector3i(((op.center - Vector3.ONE) / v.cell_size).floor())
		var hi: Vector3i = Vector3i(((op.center + Vector3.ONE) / v.cell_size).ceil())
		v.carve(CarveOp.create(op.center + Vector3(0.3, 0.1, 0.0), 0.25, 0.2, 3), 0.0, 3)  # dug ice to blend with
		var before: PitRegion = v.extract(lo, hi)
		v.carve(op, 0.0, 3)
		var after: PitRegion = v.extract(lo, hi)
		var brush: CarveBrush = CarveBrush.new()
		brush.setup(op)
		var limit: float = v.clamp_limit()
		var reach: Vector3 = brush.half_extent()
		var worst: float = 0.0
		var changed: int = 0
		for i: int in before.values.size():
			var p: Vector3 = before.point_position(i % before.points.x, (i / before.points.x) % before.points.y,
					i / (before.points.x * before.points.y))
			var old: float = before.values[i]
			var out: Vector3 = (p - op.center).abs() - reach
			if old >= limit or maxf(out.x, maxf(out.y, out.z)) > 0.0:
				continue
			var want: float = minf(CarveBrush.blend_max(old, -brush.distance(p), op.blend if old > -limit else 0.0), limit)
			worst = maxf(worst, absf(after.values[i] - maxf(old, want)))
			changed += int(after.values[i] != old)
		check(changed > 300, "the chip changed the ice (%d points)" % changed)
		check(worst < 0.0001, "same as the brush, beam %.1f m (worst difference %.6f m)" % [length, worst])


func test_ice_away_from_the_rim_needs_no_point_checks() -> void:
	# The quick check never passed since the pit got its round rim, so every
	# point of every chip was looked up one by one (BUGS B-070).
	var v: PitVolume = _pit()
	var c: Vector2 = PitOutline.centre(CONFIG)
	var y: float = v.surface_y - 2.0
	check(_small_box_is_free(v, Vector3(c.x + 8.0, y, c.y)), "ice well inside the pit is free to cut")
	var rim: float = PitOutline.radius_at(CONFIG, 0.0) * CONFIG.rim_scale(y)
	check(not _small_box_is_free(v, Vector3(c.x + rim - 0.1, y, c.y)), "ice at the rim is not")


## Whether the rules let the box of 4 x 4 x 4 points at `p` be cut without
## asking about each point.
func _small_box_is_free(v: PitVolume, p: Vector3) -> bool:
	var lo: Vector3i = Vector3i(p / v.cell_size)
	var hi: Vector3i = lo + Vector3i.ONE * 3
	return v.rules.box_is_free(lo, hi, Vector3(lo) * v.cell_size, Vector3(hi) * v.cell_size, 7)


func test_quick_loose_piece_check_agrees_with_the_full_search() -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 5
	var found: int = 0
	for round_number: int in 60:
		var region: PitRegion = PitRegion.new()
		region.cell_size = 0.06
		region.points = Vector3i(9, 8, 7)
		region.values.resize(9 * 8 * 7)
		var share: float = rng.randf_range(0.05, 0.5)
		for i: int in region.values.size():
			region.values[i] = -0.05 if rng.randf() < share else 0.18
		var plain: IceVolume = IceVolume.new()  # always searches point by point
		plain.cell_size = region.cell_size
		plain.points = region.points
		plain.values = region.values.duplicate()
		var a: IceCarveResult = IceCarveResult.new()
		a.max_point = region.points - Vector3i.ONE
		var b: IceCarveResult = IceCarveResult.new()
		b.max_point = a.max_point
		region.remove_loose_pieces(a, 3.0)
		plain.remove_loose_pieces(b, 3.0)
		found += b.loose_pieces
		check(region.values == plain.values and a.loose_pieces == b.loose_pieces,
				"round %d: same pieces (%d and %d)" % [round_number, a.loose_pieces, b.loose_pieces])
	check(found > 50, "the rounds had loose pieces to find (%d)" % found)
