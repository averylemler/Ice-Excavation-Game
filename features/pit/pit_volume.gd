class_name PitVolume
extends PitStore
## The open pit's ice as data, and everything that changes it: cutting chips,
## shapes and finds' hollows out, and adding ice (mounds, a cave-in's rubble).
## How it is stored and read is the PitStore half.
## Carving respects what can't be cut (PitRules: rock skin, camp posts,
## layers too hard for the tool). Deterministic on every PC.
## Must NOT know about meshes, nodes, players, money or the network.

const LITRES_PER_CUBIC_METRE: float = 1000.0


## A copy for worker threads holding only the changed chunks in `keys`.
## (Packed arrays are shared by reference, so each one is duplicated.)
func snapshot(keys: Array[Vector3i]) -> PitVolume:
	var copy: PitVolume = PitVolume.new()
	copy._config = _config
	copy.cell_size = cell_size
	copy.chunk_cells = chunk_cells
	copy.surface_y = surface_y
	copy.points = points
	copy.chunk_count = chunk_count
	copy._limit = _limit
	copy.rules = rules.snapshot()
	for key: Vector3i in keys:
		if _chunks.has(key):
			copy._chunks[key] = _chunks[key].duplicate()
	return copy


## Dense copy of grid points lo..hi (inclusive, clamped to the grid).
func extract(lo: Vector3i, hi: Vector3i) -> PitRegion:
	return PitRegion.from_volume(self, lo, hi)


## Carves one chip (tool tier in op.tier). Small loose pieces it breaks free
## are collected too, like IceVolume.carve().
func carve(op: CarveOp, loose_max_litres: float, loose_margin_cells: int) -> IceCarveResult:
	var shape: PitCutShape = PitCutShape.for_chip(op, clampf(op.blend, 0.0, _limit))
	return _cut(shape, op.tier, loose_max_litres, loose_margin_cells, op.smooth_passes)


## Removes any shape given as a signed-distance function (a find's own space).
## `half` = half the size of a box around `center` that holds the shape.
## Ignores hardness (finds are hollowed out when the pit is made). The shape
## must be a true distance (changes at most 1 m per metre) so blocks can be skipped.
func subtract_shape(center: Vector3, half: Vector3, shape_distance: Callable) -> IceCarveResult:
	return _cut(PitCutShape.for_box(AABB(center - half, half * 2.0), shape_distance), CarveOp.ANY_TIER, 0.0, 0)


## Cuts a true distance shape held inside `box` with a tool of `tier`, no
## loose-piece pass (a saw groove; PitBlockFinder takes the pieces after).
func cut_shape(box: AABB, shape_distance: Callable, tier: int) -> IceCarveResult:
	return _cut(PitCutShape.for_box(box, shape_distance), tier, 0.0, 0)


## Stores a dense copy back after pieces were taken out of it (PitBlockFinder).
## `before` = its values when extracted. Returns litres removed.
func store_region(region: PitRegion, before: PackedFloat32Array, lo: Vector3i,
		result: IceCarveResult) -> float:
	return _write_back(region, before, lo, CarveOp.ANY_TIER, result, Vector3i.ZERO, region.points - Vector3i.ONE)


## Adds ice: everything inside the shape (signed distance, negative = inside)
## becomes ice. Used for the mounds when a pit is made.
func add_shape(box: AABB, shape_distance: Callable) -> void:
	var lo: Vector3i = Vector3i((box.position / cell_size).floor()) - Vector3i.ONE * int(CLAMP_CELLS + 1)
	var hi: Vector3i = Vector3i((box.end / cell_size).ceil()) + Vector3i.ONE * int(CLAMP_CELLS + 1)
	lo = lo.clamp(Vector3i.ONE, points - Vector3i.ONE * 2)
	hi = hi.clamp(Vector3i.ONE, points - Vector3i.ONE * 2)
	var region: PitRegion = extract(lo, hi)
	var before: PackedFloat32Array = region.values.duplicate()
	PitCutShape.fill(region, lo, hi, cell_size, _limit, shape_distance)
	_write_back(region, before, lo, CarveOp.ANY_TIER, IceCarveResult.new(), Vector3i.ZERO, region.points - Vector3i.ONE)


# Cuts `shape` (inside shape.half_extent of its centre, plus a cell) out of
# the stored points. smooth_passes > 0 wears down fins and spikes around it
# afterwards (IceVolume.smooth_bumps).
func _cut(shape: PitCutShape, tier: int, loose_max: float, margin: int, smooth_passes: int = 0) -> IceCarveResult:
	var result: IceCarveResult = IceCarveResult.new()
	var reach: Vector3 = shape.half_extent + Vector3.ONE * cell_size
	var b_lo: Vector3i = Vector3i(((shape.center - reach) / cell_size).floor())
	var b_hi: Vector3i = Vector3i(((shape.center + reach) / cell_size).ceil())
	var lo: Vector3i = (b_lo - Vector3i.ONE * margin).clamp(Vector3i.ZERO, points - Vector3i.ONE)
	var hi: Vector3i = (b_hi + Vector3i.ONE * margin).clamp(Vector3i.ZERO, points - Vector3i.ONE)
	result.min_point = lo
	result.max_point = hi
	result.area = AABB(point_position(lo), point_position(hi) - point_position(lo)).grow(cell_size)
	var region: PitRegion = extract(lo, hi)
	var before: PackedFloat32Array = region.values.duplicate()
	if smooth_passes > 0:
		shape.smooth_band = IceVolume.SMOOTH_BAND_CELLS * cell_size
	var chip_occupancy: float = shape.cut(region, lo, b_lo.clamp(lo, hi), b_hi.clamp(lo, hi), cell_size,
			_limit, rules, tier, result)
	if smooth_passes > 0:
		region.smooth_bumps(shape.near_surface, smooth_passes)  # only points the cut was allowed to change
	if loose_max > 0.0:
		var loose: IceCarveResult = IceCarveResult.new()
		loose.max_point = region.points - Vector3i.ONE
		region.remove_loose_pieces(loose, loose_max)
		result.loose_pieces = loose.loose_pieces
	# Wearing down fins and loose pieces can change points the cut didn't.
	var only_cut: bool = smooth_passes <= 0 and loose_max <= 0.0
	var from: Vector3i = shape.touched_lo - lo if only_cut else Vector3i.ZERO
	var to: Vector3i = shape.touched_hi - lo if only_cut else region.points - Vector3i.ONE
	var total: float = _write_back(region, before, lo, tier, result, from, to)
	result.litres = minf(chip_occupancy * _litres_per_point(), total)
	result.loose_litres = total - result.litres
	return result


# Stores the changed points of a carved region, looking only at its points
# from..to. Keeps anything protected that
# loose-piece removal took. Sets result.value_litres; returns litres removed.
# Narrows result.min_point / max_point to the points that really changed
# (max < min if none), so only those chunks are remeshed (BUGS B-022).
func _write_back(region: PitRegion, before: PackedFloat32Array, lo: Vector3i, tier: int,
		result: IceCarveResult, from: Vector3i, to: Vector3i) -> float:
	var dim: Vector3i = region.points
	var width: int = to.x - from.x + 1
	var c: int = chunk_cells
	var removed: float = 0.0
	var value: float = 0.0
	var touched: Dictionary[Vector3i, bool] = {}
	var check_protected: bool = result.loose_pieces > 0  # only loose removal can take protected ice
	var changed_lo: Vector3i = points
	var changed_hi: Vector3i = -Vector3i.ONE
	var values: PackedFloat32Array = region.values
	for z: int in range(from.z, to.z + 1):
		var gz: int = lo.z + z
		var cz: int = gz / c
		for y: int in range(from.y, to.y + 1):
			var row_start: int = dim.x * (y + dim.y * z)
			var first: int = row_start + from.x
			if values.slice(first, first + width) == before.slice(first, first + width):
				continue  # nothing changed in this row (native compare, fast)
			var gy: int = lo.y + y
			var cy: int = gy / c
			var chunk_row: int = c * ((gy - cy * c) + c * (gz - cz * c))
			var row_value: float = rules.value_at(gy * cell_size)
			var cx: int = -1
			var data: PackedFloat32Array
			var row_gone: float = 0.0
			for x: int in range(from.x, to.x + 1):
				var new_value: float = values[row_start + x]
				var old: float = before[row_start + x]
				if new_value == old:
					continue
				var gx: int = lo.x + x
				if check_protected and new_value >= _limit and old < _limit:
					var g: Vector3i = Vector3i(gx, gy, gz)
					if rules.is_protected(g, Vector3(g) * cell_size, tier):
						continue  # a loose piece included protected ice: keep it
				if gx / c != cx:
					cx = gx / c
					var key: Vector3i = Vector3i(cx, cy, cz)
					if not touched.has(key):
						touched[key] = true
						_chunks[key] = _materialize(key)
					data = _chunks[key]  # packed arrays are shared by reference
				data[chunk_row + gx - cx * c] = new_value
				changed_lo.x = mini(changed_lo.x, gx)
				changed_hi.x = maxi(changed_hi.x, gx)
				row_gone += _occupancy(old) - _occupancy(new_value)
			if cx >= 0:
				changed_lo = Vector3i(changed_lo.x, mini(changed_lo.y, gy), mini(changed_lo.z, gz))
				changed_hi = Vector3i(changed_hi.x, maxi(changed_hi.y, gy), maxi(changed_hi.z, gz))
				removed += row_gone
				value += row_gone * row_value
	for key: Vector3i in touched:
		if _chunks[key].count(_limit) == _chunks[key].size():
			_chunks[key] = PackedFloat32Array()  # dug out completely: keep only the marker
	result.min_point = changed_lo
	result.max_point = changed_hi
	result.value_litres = value * _litres_per_point()
	return removed * _litres_per_point()


func _occupancy(v: float) -> float:
	return clampf(0.5 - v / cell_size, 0.0, 1.0)


func _litres_per_point() -> float:
	return cell_size * cell_size * cell_size * LITRES_PER_CUBIC_METRE
