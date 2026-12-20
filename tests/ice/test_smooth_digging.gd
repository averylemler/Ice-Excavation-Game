extends TestCase
## Smooth digging: chips round off the ridges where they meet dug ice
## (CarveOp.blend) and wear down thin fins and spikes (CarveOp.smooth_passes).
## See DECISIONS "Smooth digging".

const PIT_CONFIG: PitConfig = preload("res://data/pit/pit_config.tres")


func _block() -> IceVolume:
	var v: IceVolume = IceVolume.new()
	v.setup(Vector3(1.0, 1.0, 1.0), 0.04, 2)
	return v


func _op(center: Vector3, radius: float, seed: int, smooth: bool) -> CarveOp:
	var op: CarveOp = CarveOp.create(center, radius, 0.25, seed)
	if smooth:
		op.blend = radius
		op.smooth_passes = 2
	return op


# Two chips side by side in the top of a block, with or without smoothing.
func _two_chips(gap: float, smooth: bool) -> IceVolume:
	var v: IceVolume = _block()
	v.carve(_op(Vector3(0.5 - gap * 0.5, 1.0, 0.5), 0.15, 1, smooth))
	v.carve(_op(Vector3(0.5 + gap * 0.5, 1.0, 0.5), 0.15, 2, smooth))
	return v


func test_blend_max_only_ever_removes_ice() -> void:
	for pair: Vector2 in [Vector2(-0.1, 0.05), Vector2(0.0, 0.0), Vector2(0.03, 0.02), Vector2(-0.2, 0.2)]:
		var hard: float = maxf(pair.x, pair.y)
		check(CarveBrush.blend_max(pair.x, pair.y, 0.1) >= hard, "blend %s >= plain max" % pair)
	check_eq(CarveBrush.blend_max(-0.3, 0.2, 0.1), 0.2, "far apart values are not blended")
	check_eq(CarveBrush.blend_max(0.01, 0.02, 0.0), 0.02, "k = 0 is the old hard edge")


func test_ridge_between_chips_is_lower() -> void:
	var hard: IceVolume = _two_chips(0.2, false)
	var smooth: IceVolume = _two_chips(0.2, true)
	# The crease between the two chips is about 11 cm below the top.
	var ridge: Vector3 = Vector3(0.5, 0.875, 0.5)
	check(hard.sample(ridge) < 0.0, "without smoothing the ridge is ice (%.3f)" % hard.sample(ridge))
	check(smooth.sample(ridge) > hard.sample(ridge) + 0.005,
			"smoothing wears the ridge down (%.3f -> %.3f)" % [hard.sample(ridge), smooth.sample(ridge)])


func test_thin_fin_between_chips_is_worn_away() -> void:
	var hard: IceVolume = _two_chips(0.3, false)
	var smooth: IceVolume = _two_chips(0.3, true)
	var fin: Vector3 = Vector3(0.5, 0.96, 0.5)
	check(hard.sample(fin) < 0.0, "without smoothing a thin fin stands between the chips")
	check(smooth.sample(fin) > 0.0, "with smoothing the fin is gone (%.3f)" % smooth.sample(fin))


func test_smoothing_never_adds_ice_and_stays_local() -> void:
	var hard: IceVolume = _block()
	var smooth: IceVolume = _block()
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 5
	for i: int in 30:
		var at: Vector3 = Vector3(rng.randf_range(0.3, 0.7), rng.randf_range(0.7, 1.0), rng.randf_range(0.3, 0.7))
		var r: float = rng.randf_range(0.05, 0.12)
		hard.carve(_op(at, r, i, false))
		smooth.carve(_op(at, r, i, true))
	var more_ice: int = 0
	for i: int in hard.values.size():
		if smooth.values[i] < hard.values[i] - 0.000001:
			more_ice += 1
	check_eq(more_ice, 0, "no grid point has more ice with smoothing")
	var extra: float = hard.total_litres() - smooth.total_litres()
	check(extra > 0.0, "smoothing removed a little more ice (%.2f L)" % extra)
	check_near(smooth.sample(Vector3(0.5, 0.2, 0.5)), hard.sample(Vector3(0.5, 0.2, 0.5)), 0.0001,
			"ice far below the dig is untouched")


func test_smooth_carve_is_deterministic_over_the_network() -> void:
	var a: IceVolume = _block()
	var b: IceVolume = _block()
	for i: int in 6:
		var op: CarveOp = _op(Vector3(0.4 + i * 0.04, 1.0, 0.5), 0.1, 40 + i, true)
		a.carve(op)
		var sent: CarveOp = CarveOp.from_dict(op.to_dict())
		check_eq(sent.blend, op.blend, "blend survives the round trip")
		check_eq(sent.smooth_passes, op.smooth_passes, "smooth passes survive the round trip")
		b.carve(sent)
	check(a.values == b.values, "identical ice on every PC")


func test_old_ops_without_smoothing_still_load() -> void:
	var op: CarveOp = CarveOp.from_dict({"c": Vector3.ONE, "r": 0.1})
	check_eq(op.blend, 0.0, "missing blend = hard edges")
	check_eq(op.smooth_passes, 0, "missing passes = no smoothing")


func test_pit_smoothing_respects_hard_layers() -> void:
	# Dig in the top layer with a weak tool right down to the harder layer,
	# with and without smoothing: below the boundary both must match exactly.
	var hard: PitVolume = _dig_to_boundary(false)
	var smooth: PitVolume = _dig_to_boundary(true)
	var boundary: float = PIT_CONFIG.layer_top(1)
	var changed: int = 0
	var h: float = hard.cell_size
	for gx: int in range(int(7.6 / h), int(8.6 / h)):
		for gz: int in range(int(7.6 / h), int(8.6 / h)):
			for gy: int in range(int((boundary - 0.4) / h), int(boundary / h)):
				var g: Vector3i = Vector3i(gx, gy, gz)
				if gy * h >= boundary or not hard.rules.is_protected(g, Vector3(g) * h, 1):
					continue
				if smooth.get_point(gx, gy, gz) != hard.get_point(gx, gy, gz):
					changed += 1
	check_eq(changed, 0, "protected glacier ice is never smoothed away by a weak tool")
	check(smooth.sample(Vector3(8.0, boundary + 0.1, 8.0)) > 0.0, "the top layer above it was dug")


func _dig_to_boundary(smooth: bool) -> PitVolume:
	var v: PitVolume = PitVolume.new()
	v.setup(PIT_CONFIG)
	var boundary: float = PIT_CONFIG.layer_top(1)
	for i: int in 9:
		var op: CarveOp = _op(Vector3(7.9 + (i % 3) * 0.1, boundary + 0.05, 7.9 + (i / 3) * 0.1), 0.2, 60 + i, smooth)
		op.tier = 1
		v.carve(op, 3.0, 3)
	return v


func test_pit_terrain_sets_smoothing_from_config() -> void:
	var config: IceConfig = load("res://data/ice_config.tres") as IceConfig
	check(config.carve_blend_ratio > 0.0, "dug ice is smoothed in the game")
	check(config.carve_smooth_passes > 0, "fins are worn down in the game")

