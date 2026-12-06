class_name IceVolume
extends RefCounted
## The ice block as data: a 3D grid of signed distances (an "SDF").
## Each grid point stores how far it is from the ice surface:
## negative = inside ice, positive = air. Local space: the block's min corner is
## (0,0,0) and it extends to block_size. A few cells of air pad the outside.
## Owns: the grid, carving it, measuring litres removed, save bytes.
## Must NOT know about meshes, nodes, players, money or the network.

## Grid values are clamped to +/- this many cells (keeps numbers tidy).
const CLAMP_CELLS: float = 3.0
const LITRES_PER_CUBIC_METRE: float = 1000.0

var block_size: Vector3 = Vector3.ONE
var cell_size: float = 0.04
var padding_cells: int = 2
## Number of grid POINTS on each axis (cells = points - 1).
var points: Vector3i = Vector3i.ZERO
## Local position of grid point (0,0,0).
var origin: Vector3 = Vector3.ZERO
var values: PackedFloat32Array = PackedFloat32Array()


## Creates a solid block of ice of the given size.
func setup(p_block_size: Vector3, p_cell_size: float, p_padding_cells: int) -> void:
	block_size = p_block_size
	cell_size = p_cell_size
	padding_cells = p_padding_cells
	var cells: Vector3i = Vector3i((block_size / cell_size).ceil())
	points = cells + Vector3i.ONE * (1 + 2 * padding_cells)
	origin = -Vector3.ONE * padding_cells * cell_size
	values.resize(points.x * points.y * points.z)
	var limit: float = CLAMP_CELLS * cell_size
	for z: int in points.z:
		for y: int in points.y:
			for x: int in points.x:
				var d: float = original_distance(point_position(x, y, z))
				values[index(x, y, z)] = clampf(d, -limit, limit)


## Flat array index of a grid point.
func index(x: int, y: int, z: int) -> int:
	return x + points.x * (y + points.y * z)


## Local position of a grid point.
func point_position(x: int, y: int, z: int) -> Vector3:
	return origin + Vector3(x, y, z) * cell_size


## Number of cells on each axis.
func cell_count() -> Vector3i:
	return points - Vector3i.ONE


## Signed distance to the UNCARVED block (a plain box). Used for setup and for
## telling freshly cut surfaces apart from the original outer faces.
func original_distance(p: Vector3) -> float:
	var half: Vector3 = block_size * 0.5
	var q: Vector3 = (p - half).abs() - half
	return q.max(Vector3.ZERO).length() + minf(maxf(q.x, maxf(q.y, q.z)), 0.0)


## Smoothly interpolated value at any local position (air outside the grid).
func sample(p: Vector3) -> float:
	var g: Vector3 = (p - origin) / cell_size
	var i: Vector3i = Vector3i(g.floor())
	if i.x < 0 or i.y < 0 or i.z < 0 or i.x >= points.x - 1 or i.y >= points.y - 1 or i.z >= points.z - 1:
		return CLAMP_CELLS * cell_size
	var f: Vector3 = g - Vector3(i)
	var c00: float = lerpf(values[index(i.x, i.y, i.z)], values[index(i.x + 1, i.y, i.z)], f.x)
	var c10: float = lerpf(values[index(i.x, i.y + 1, i.z)], values[index(i.x + 1, i.y + 1, i.z)], f.x)
	var c01: float = lerpf(values[index(i.x, i.y, i.z + 1)], values[index(i.x + 1, i.y, i.z + 1)], f.x)
	var c11: float = lerpf(values[index(i.x, i.y + 1, i.z + 1)], values[index(i.x + 1, i.y + 1, i.z + 1)], f.x)
	return lerpf(lerpf(c00, c10, f.y), lerpf(c01, c11, f.y), f.z)


## Carves one chip. Returns litres of ice removed and the touched grid range.
func carve(op: CarveOp) -> IceCarveResult:
	var brush: CarveBrush = CarveBrush.new()
	brush.setup(op)
	return _subtract(op.center, brush.max_reach() + cell_size, brush.distance)


## Removes any shape given as a signed-distance function (Callable(Vector3) -> float).
## Used to hollow out the space the specimen occupies.
func subtract_shape(center: Vector3, reach: float, shape_distance: Callable) -> IceCarveResult:
	return _subtract(center, reach, shape_distance)


## A cheap read-only copy for worker threads. The values array is shared
## copy-on-write, so later carves on the original never touch the copy.
func snapshot() -> IceVolume:
	var copy: IceVolume = IceVolume.new()
	copy.block_size = block_size
	copy.cell_size = cell_size
	copy.padding_cells = padding_cells
	copy.points = points
	copy.origin = origin
	copy.values = values
	return copy


## Total litres of ice currently in the block.
func total_litres() -> float:
	var total: float = 0.0
	for v: float in values:
		total += _occupancy(v)
	return total * _litres_per_point()


## Grid as compressed bytes, for save files and late-joining players.
func to_bytes() -> PackedByteArray:
	return values.to_byte_array().compress(FileAccess.COMPRESSION_ZSTD)


## Restores the grid from to_bytes(). Returns false if the size does not match.
func from_bytes(data: PackedByteArray) -> bool:
	var raw: PackedByteArray = data.decompress(values.size() * 4, FileAccess.COMPRESSION_ZSTD)
	if raw.size() != values.size() * 4:
		return false
	values = raw.to_float32_array()
	return true


func _subtract(center: Vector3, reach: float, shape_distance: Callable) -> IceCarveResult:
	var result: IceCarveResult = IceCarveResult.new()
	var lo: Vector3i = Vector3i(((center - Vector3.ONE * reach - origin) / cell_size).floor())
	var hi: Vector3i = Vector3i(((center + Vector3.ONE * reach - origin) / cell_size).ceil())
	lo = lo.clamp(Vector3i.ZERO, points - Vector3i.ONE)
	hi = hi.clamp(Vector3i.ZERO, points - Vector3i.ONE)
	result.min_point = lo
	result.max_point = hi
	var limit: float = CLAMP_CELLS * cell_size
	var removed: float = 0.0
	for z: int in range(lo.z, hi.z + 1):
		for y: int in range(lo.y, hi.y + 1):
			for x: int in range(lo.x, hi.x + 1):
				var idx: int = index(x, y, z)
				var old: float = values[idx]
				if old >= limit:
					continue  # already air, nothing to remove
				var shape_d: float = shape_distance.call(point_position(x, y, z))
				var cut: float = -shape_d
				if cut > old:
					var new_value: float = minf(cut, limit)
					values[idx] = new_value
					removed += _occupancy(old) - _occupancy(new_value)
	result.litres = removed * _litres_per_point()
	return result


## How much of a grid point's little cube counts as ice (0..1), smooth across the surface.
func _occupancy(v: float) -> float:
	return clampf(0.5 - v / cell_size, 0.0, 1.0)


func _litres_per_point() -> float:
	return cell_size * cell_size * cell_size * LITRES_PER_CUBIC_METRE
