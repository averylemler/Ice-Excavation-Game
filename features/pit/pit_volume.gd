class_name PitVolume
extends RefCounted
## The open pit's ice as data: a big signed-distance grid (like IceVolume)
## that is stored SPARSELY. Only chunks that were changed keep their numbers;
## every other chunk is computed from the flat original surface on demand, and
## chunks that were dug out completely shrink to an "all air" marker. So memory
## grows with the surface you dug, not with the size of the pit.
## Carving respects what can't be cut (PitRules: rock skin, camp posts,
## layers too hard for the tool).
## Ice only fills the inside of the rim (PitOutline); outside it is air.
## Grid point (0,0,0) is at pit-space (0,0,0). Deterministic on every PC.
## Must NOT know about meshes, nodes, players, money or the network.

const CLAMP_CELLS: float = 3.0
const LITRES_PER_CUBIC_METRE: float = 1000.0

var cell_size: float = 0.06
var chunk_cells: int = 16
var points: Vector3i = Vector3i.ZERO
var chunk_count: Vector3i = Vector3i.ZERO
var surface_y: float = 0.0
## Layers, hardness and value of every spot.
var rules: PitRules = PitRules.new()

var _config: PitConfig = null
var _limit: float = 0.0
## Changed chunks: chunk coord -> its points (chunk_cells^3). Empty = all air.
var _chunks: Dictionary[Vector3i, PackedFloat32Array] = {}


## Sets up an untouched pit from the config.
func setup(config: PitConfig) -> void:
	_config = config
	cell_size = config.cell_size
	chunk_cells = config.chunk_cells
	surface_y = config.depth()
	_limit = CLAMP_CELLS * cell_size
	points = Vector3i(ceili(config.size_xz.x / cell_size) + 1,
			ceili(surface_y / cell_size) + 1 + config.air_cells_above,
			ceili(config.size_xz.y / cell_size) + 1)
	chunk_count = Vector3i((Vector3(points) / chunk_cells).ceil())
	rules.setup(config, points)
	rules.outline = PitOutline.grid(config, points, cell_size, _limit)
	_chunks.clear()


## A copy for worker threads holding only the changed chunks in `keys`.
## (Packed arrays are shared by reference, so each one is duplicated.)
func snapshot(keys: Array[Vector3i]) -> PitVolume:
	var copy: PitVolume = PitVolume.new()
	copy.setup(_config)
	copy.rules.soft_boxes = rules.soft_boxes.duplicate()
	copy.rules.mounds = rules.mounds.duplicate()
	copy.rules.outline = rules.outline
	for key: Vector3i in keys:
		if _chunks.has(key):
			copy._chunks[key] = _chunks[key].duplicate()
	return copy


## Surface-row chunks the rim crosses: meshed for real when a pit is made,
## because the flat sheet (PitSurface) can't draw the rim's edge.
func rim_chunks() -> Array[Vector3i]:
	var states: PackedByteArray = PitOutline.column_states(_config, points, cell_size, _limit, chunk_cells)
	var row: int = floori(surface_y / cell_size) / chunk_cells
	var out: Array[Vector3i] = []
	for cz: int in chunk_count.z:
		for cx: int in chunk_count.x:
			if states[cx + chunk_count.x * cz] == PitOutline.EDGE:
				out.append(Vector3i(cx, row, cz))
	return out


## INSIDE / EDGE / OUTSIDE for each chunk column (cx + chunk_count.x * cz).
func column_states() -> PackedByteArray:
	return PitOutline.column_states(_config, points, cell_size, _limit, chunk_cells)


## True if this chunk was ever changed (it is meshed for real, not as flat surface).
func is_changed(chunk: Vector3i) -> bool:
	return _chunks.has(chunk)


## Every changed chunk.
func changed_chunks() -> Array[Vector3i]:
	return _chunks.keys()


## Pit-space position of a grid point.
func point_position(p: Vector3i) -> Vector3:
	return Vector3(p) * cell_size


## Grid value at a point (air above the grid, rock-hard ice outside it).
func get_point(x: int, y: int, z: int) -> float:
	if y >= points.y:
		return _limit
	if x < 0 or y < 0 or z < 0 or x >= points.x or z >= points.z:
		return -_limit
	var key: Vector3i = Vector3i(x / chunk_cells, y / chunk_cells, z / chunk_cells)
	var data: PackedFloat32Array = _chunks.get(key, PackedFloat32Array())
	if not _chunks.has(key):
		return _original(x, y, z)
	if data.is_empty():
		return _limit
	var l: Vector3i = Vector3i(x, y, z) - key * chunk_cells
	return data[l.x + chunk_cells * (l.y + chunk_cells * l.z)]


## Smoothly interpolated value at a pit-space position.
func sample(p: Vector3) -> float:
	var g: Vector3 = p / cell_size
	var i: Vector3i = Vector3i(g.floor())
	var f: Vector3 = g - Vector3(i)
	var c00: float = lerpf(get_point(i.x, i.y, i.z), get_point(i.x + 1, i.y, i.z), f.x)
	var c10: float = lerpf(get_point(i.x, i.y + 1, i.z), get_point(i.x + 1, i.y + 1, i.z), f.x)
	var c01: float = lerpf(get_point(i.x, i.y, i.z + 1), get_point(i.x + 1, i.y, i.z + 1), f.x)
	var c11: float = lerpf(get_point(i.x, i.y + 1, i.z + 1), get_point(i.x + 1, i.y + 1, i.z + 1), f.x)
	return lerpf(lerpf(c00, c10, f.y), lerpf(c01, c11, f.y), f.z)


## Dense copy of grid points lo..hi (inclusive, clamped to the grid).
func extract(lo: Vector3i, hi: Vector3i) -> PitRegion:
	lo = lo.clamp(Vector3i.ZERO, points - Vector3i.ONE)
	hi = hi.clamp(Vector3i.ZERO, points - Vector3i.ONE)
	var region: PitRegion = PitRegion.new()
	region.cell_size = cell_size
	region.padding_cells = 0
	region.block_size = Vector3(points - Vector3i.ONE) * cell_size
	region.points = hi - lo + Vector3i.ONE
	region.origin = Vector3(lo) * cell_size
	region.surface_y = surface_y
	region.mounds = rules.mounds
	region.layer_bottoms = rules.layer_bottoms
	region.layer_shades = rules.layer_shades
	# Built by appending whole row pieces (native copies), not point by point:
	# meshing extracts thousands of points per chunk on worker threads.
	region.values = PackedFloat32Array()
	var c: int = chunk_cells
	var air_row: PackedFloat32Array = PackedFloat32Array()
	air_row.resize(c)
	air_row.fill(_limit)
	var flat_row: PackedFloat32Array = PackedFloat32Array()
	flat_row.resize(c)
	var states: PackedByteArray = column_states()
	for z: int in range(lo.z, hi.z + 1):
		var cz: int = z / c
		var lz: int = z - cz * c
		for y: int in range(lo.y, hi.y + 1):
			var cy: int = y / c
			var row: int = c * ((y - cy * c) + c * lz)
			var flat: float = clampf(y * cell_size - surface_y, -_limit, _limit)
			flat_row.fill(flat)
			var x: int = lo.x
			while x <= hi.x:
				var cx: int = x / c
				var seg_end: int = mini(hi.x, cx * c + c - 1)
				var from: int = x - cx * c
				var to: int = seg_end - cx * c + 1
				var key: Vector3i = Vector3i(cx, cy, cz)
				if not _chunks.has(key):
					if states[cx + chunk_count.x * cz] == PitOutline.INSIDE:
						region.values.append_array(flat_row.slice(from, to))
					else:
						for gx: int in range(x, seg_end + 1):
							region.values.append(maxf(flat, rules.outline[gx + points.x * z]))
				else:
					var data: PackedFloat32Array = _chunks[key]
					if data.is_empty():
						region.values.append_array(air_row.slice(from, to))
					else:
						region.values.append_array(data.slice(row + from, row + to))
				x = seg_end + 1
	return region


## Carves one chip (tool tier in op.tier). Small loose pieces it breaks free
## are collected too, like IceVolume.carve().
func carve(op: CarveOp, loose_max_litres: float, loose_margin_cells: int) -> IceCarveResult:
	var shape: PitCutShape = PitCutShape.for_chip(op)
	return _cut(shape, shape.outer_radius + cell_size, op.tier, loose_max_litres, loose_margin_cells)


## Removes any shape given as a signed-distance function (a find's own space).
## Ignores hardness (finds are hollowed out when the pit is made). The shape
## must be a true distance (changes at most 1 m per metre) so blocks can be skipped.
func subtract_shape(center: Vector3, reach: float, shape_distance: Callable) -> IceCarveResult:
	return _cut(PitCutShape.for_distance(center, shape_distance), reach, CarveOp.ANY_TIER, 0.0, 0)


## Adds ice: everything inside the shape (signed distance, negative = inside)
## becomes ice. Used for the mounds when a pit is made.
func add_shape(box: AABB, shape_distance: Callable) -> void:
	var lo: Vector3i = Vector3i((box.position / cell_size).floor()) - Vector3i.ONE * int(CLAMP_CELLS + 1)
	var hi: Vector3i = Vector3i((box.end / cell_size).ceil()) + Vector3i.ONE * int(CLAMP_CELLS + 1)
	lo = lo.clamp(Vector3i.ONE, points - Vector3i.ONE * 2)
	hi = hi.clamp(Vector3i.ONE, points - Vector3i.ONE * 2)
	var region: PitRegion = extract(lo, hi)
	var before: PackedFloat32Array = region.values.duplicate()
	var dim: Vector3i = region.points
	# 4x4x4 blocks first (the mound shape is only roughly a distance, so the
	# margin is doubled): far outside = unchanged, deep inside = solid ice.
	var margin: float = 2.0 * 3.0 * cell_size * 0.5 * sqrt(3.0)
	for bz: int in range(lo.z, hi.z + 1, 4):
		for by: int in range(lo.y, hi.y + 1, 4):
			for bx: int in range(lo.x, hi.x + 1, 4):
				var b_hi: Vector3i = Vector3i(bx + 3, by + 3, bz + 3).min(hi)
				var mid: Vector3 = (Vector3(bx, by, bz) + Vector3(b_hi)) * 0.5 * cell_size
				var d_mid: float = shape_distance.call(mid)
				if d_mid - margin >= _limit:
					continue
				var solid: bool = d_mid + margin <= -_limit
				for z: int in range(bz, b_hi.z + 1):
					for y: int in range(by, b_hi.y + 1):
						for x: int in range(bx, b_hi.x + 1):
							var i: int = (x - lo.x) + dim.x * ((y - lo.y) + dim.y * (z - lo.z))
							if region.values[i] <= -_limit:
								continue
							var raw: float = -_limit if solid else shape_distance.call(Vector3(x, y, z) * cell_size)
							region.values[i] = minf(region.values[i], clampf(raw, -_limit, _limit))
	_write_back(region, before, lo, CarveOp.ANY_TIER, IceCarveResult.new())


## Every changed chunk's points (empty = all air). Shared, do not modify:
## used by PitVolumeCodec for save files.
func chunk_data() -> Dictionary[Vector3i, PackedFloat32Array]:
	return _chunks


## Replaces all changed chunks (PitVolumeCodec, loading a save).
func set_chunk_data(data: Dictionary[Vector3i, PackedFloat32Array]) -> void:
	_chunks = data


## Rough memory used by changed chunks, in MB (debug overlay).
func memory_mb() -> float:
	var full: int = 0
	for values: PackedFloat32Array in _chunks.values():
		full += 1 if not values.is_empty() else 0
	return full * chunk_cells * chunk_cells * chunk_cells * 4.0 / 1048576.0


# The untouched value at a grid point: flat ice up to the surface, inside the rim.
func _original(x: int, y: int, z: int) -> float:
	return maxf(clampf(y * cell_size - surface_y, -_limit, _limit), rules.outline[x + points.x * z])


# Cuts `shape` (reaching `reach` from its centre) out of the stored points.
func _cut(shape: PitCutShape, reach: float, tier: int, loose_max: float, margin: int) -> IceCarveResult:
	var result: IceCarveResult = IceCarveResult.new()
	var b_lo: Vector3i = Vector3i(((shape.center - Vector3.ONE * reach) / cell_size).floor())
	var b_hi: Vector3i = Vector3i(((shape.center + Vector3.ONE * reach) / cell_size).ceil())
	var lo: Vector3i = (b_lo - Vector3i.ONE * margin).clamp(Vector3i.ZERO, points - Vector3i.ONE)
	var hi: Vector3i = (b_hi + Vector3i.ONE * margin).clamp(Vector3i.ZERO, points - Vector3i.ONE)
	result.min_point = lo
	result.max_point = hi
	result.area = AABB(point_position(lo), point_position(hi) - point_position(lo)).grow(cell_size)
	var region: PitRegion = extract(lo, hi)
	var before: PackedFloat32Array = region.values.duplicate()
	var chip_occupancy: float = shape.cut(region, lo, b_lo.clamp(lo, hi), b_hi.clamp(lo, hi), cell_size,
			_limit, rules, tier, result)
	if loose_max > 0.0:
		var loose: IceCarveResult = IceCarveResult.new()
		loose.max_point = region.points - Vector3i.ONE
		region.remove_loose_pieces(loose, loose_max)
		result.loose_pieces = loose.loose_pieces
	var total: float = _write_back(region, before, lo, tier, result)
	result.litres = minf(chip_occupancy * _litres_per_point(), total)
	result.loose_litres = total - result.litres
	return result


# Stores the changed points of a carved region. Keeps anything protected that
# loose-piece removal took. Sets result.value_litres; returns litres removed.
func _write_back(region: PitRegion, before: PackedFloat32Array, lo: Vector3i, tier: int,
		result: IceCarveResult) -> float:
	var dim: Vector3i = region.points
	var c: int = chunk_cells
	var removed: float = 0.0
	var value: float = 0.0
	var touched: Dictionary[Vector3i, bool] = {}
	var check_protected: bool = result.loose_pieces > 0  # only loose removal can take protected ice
	for z: int in dim.z:
		for y: int in dim.y:
			var row_start: int = dim.x * (y + dim.y * z)
			if region.values.slice(row_start, row_start + dim.x) == before.slice(row_start, row_start + dim.x):
				continue  # nothing changed in this row (native compare, fast)
			var row_value: float = rules.value_at((lo.y + y) * cell_size)
			var key: Vector3i = Vector3i(-1, -1, -1)
			var data: PackedFloat32Array
			for x: int in dim.x:
				var new_value: float = region.values[row_start + x]
				var old: float = before[row_start + x]
				if new_value == old:
					continue
				var g: Vector3i = lo + Vector3i(x, y, z)
				if check_protected and new_value >= _limit and old < _limit \
						and rules.is_protected(g, Vector3(g) * cell_size, tier):
					continue  # a loose piece included protected ice: keep it
				if g / c != key:
					key = g / c
					if not touched.has(key):
						touched[key] = true
						_chunks[key] = _materialize(key)
					data = _chunks[key]  # packed arrays are shared by reference
				var l: Vector3i = g - key * c
				data[l.x + c * (l.y + c * l.z)] = new_value
				var gone: float = _occupancy(old) - _occupancy(new_value)
				removed += gone
				value += gone * row_value
	for key: Vector3i in touched:
		if _chunks[key].count(_limit) == _chunks[key].size():
			_chunks[key] = PackedFloat32Array()  # dug out completely: keep only the marker
	result.value_litres = value * _litres_per_point()
	return removed * _litres_per_point()


# The stored points of a chunk, creating them from the original surface (or
# all air) the first time the chunk changes.
func _materialize(key: Vector3i) -> PackedFloat32Array:
	if _chunks.has(key) and not _chunks[key].is_empty():
		return _chunks[key]
	var c: int = chunk_cells
	var data: PackedFloat32Array = PackedFloat32Array()
	data.resize(c * c * c)
	if _chunks.has(key):
		data.fill(_limit)  # was all air
	else:
		var o: Vector3i = key * c
		var inside: bool = column_states()[key.x + chunk_count.x * key.z] == PitOutline.INSIDE
		for ly: int in c:
			var flat: float = clampf((o.y + ly) * cell_size - surface_y, -_limit, _limit)
			for lz: int in c:
				var row: int = c * (ly + c * lz)
				if inside:
					for lx: int in c:
						data[row + lx] = flat
					continue
				var z: int = mini(o.z + lz, points.z - 1)
				for lx: int in c:
					data[row + lx] = maxf(flat, rules.outline[mini(o.x + lx, points.x - 1) + points.x * z])
	return data


func _occupancy(v: float) -> float:
	return clampf(0.5 - v / cell_size, 0.0, 1.0)


func _litres_per_point() -> float:
	return cell_size * cell_size * cell_size * LITRES_PER_CUBIC_METRE
