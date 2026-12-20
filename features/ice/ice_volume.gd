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
## smooth_bumps() only touches points this close to the surface (in cells).
const SMOOTH_BAND_CELLS: float = 1.5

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


## How frosty (0 = glassy original face, 1 = freshly cut) the surface is at
## p with this outward normal: vertex colour red for the shader. Default: by
## depth below the original block face (IceMesher.FROST_*_CELLS).
func frost_at(p: Vector3, _normal: Vector3) -> float:
	var depth_cells: float = -original_distance(p) / cell_size
	return clampf(inverse_lerp(IceMesher.FROST_START_CELLS, IceMesher.FROST_FULL_CELLS, depth_cells), 0.0, 1.0)


## Shade of the ice at p for the shader (vertex colour green, 0..1). A plain
## volume is all one kind of ice; PitRegion overrides this per layer.
func layer_shade(_p: Vector3) -> float:
	return 0.0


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
## If loose_max_litres > 0, small pieces that the chip broke free are removed
## too (see remove_loose_pieces) and the touched range grows to cover them.
func carve(op: CarveOp, loose_max_litres: float = 0.0, loose_margin_cells: int = 3) -> IceCarveResult:
	var brush: CarveBrush = CarveBrush.new()
	brush.setup(op)
	var k: float = blend_width(op)
	var near: PackedInt32Array = PackedInt32Array()
	var band: float = SMOOTH_BAND_CELLS * cell_size if op.smooth_passes > 0 else 0.0
	var result: IceCarveResult = _subtract(op.center, brush.max_reach() + cell_size, brush.distance, k, band, near)
	if op.smooth_passes > 0:
		result.litres += smooth_bumps(near, op.smooth_passes)
	if loose_max_litres > 0.0:
		var margin: Vector3i = Vector3i.ONE * loose_margin_cells
		result.min_point = (result.min_point - margin).max(Vector3i.ZERO)
		result.max_point = (result.max_point + margin).min(points - Vector3i.ONE)
		remove_loose_pieces(result, loose_max_litres)
	return result


## Finds pieces of ice inside the result's range that are no longer connected
## to anything outside that range (so they are floating free) and removes the
## ones up to max_litres. Adds what it removed to result.loose_litres.
## Pieces are "connected" through the 6 direct neighbours of each grid point.
## Bigger free pieces are left alone (later: break them up / laser tool).
func remove_loose_pieces(result: IceCarveResult, max_litres: float) -> void:
	var lo: Vector3i = result.min_point
	var dim: Vector3i = result.max_point - lo + Vector3i.ONE
	var sx: int = dim.x
	var sxy: int = dim.x * dim.y
	# state: 0 = air, 1 = ice not yet visited, 2 = visited. edge: 1 on the range's faces.
	var state: PackedByteArray = PackedByteArray()
	state.resize(sxy * dim.z)
	var edge: PackedByteArray = PackedByteArray()
	edge.resize(sxy * dim.z)
	var grid: PackedInt32Array = PackedInt32Array()  # local index -> values index
	grid.resize(sxy * dim.z)
	for z: int in dim.z:
		for y: int in dim.y:
			var row_g: int = index(lo.x, lo.y + y, lo.z + z)
			var row_l: int = sx * y + sxy * z
			var face: bool = y == 0 or z == 0 or y == dim.y - 1 or z == dim.z - 1
			for x: int in dim.x:
				grid[row_l + x] = row_g + x
				if values[row_g + x] < 0.0:
					state[row_l + x] = 1
				if face or x == 0 or x == dim.x - 1:
					edge[row_l + x] = 1
	var limit: float = CLAMP_CELLS * cell_size
	var offsets: PackedInt32Array = PackedInt32Array([1, -1, sx, -sx, sxy, -sxy])
	var stack: PackedInt32Array = PackedInt32Array()
	var piece: PackedInt32Array = PackedInt32Array()
	for start: int in state.size():
		if state[start] != 1:
			continue
		# Flood-fill one piece, noting whether it reaches the edge of the range.
		piece.clear()
		var reaches_edge: bool = false
		state[start] = 2
		stack.append(start)
		while not stack.is_empty():
			var l: int = stack[stack.size() - 1]
			stack.resize(stack.size() - 1)
			piece.append(l)
			if edge[l] == 1:
				reaches_edge = true
				continue  # never step outside the range
			for off: int in offsets:
				var n: int = l + off
				if state[n] == 1:
					state[n] = 2
					stack.append(n)
		if reaches_edge:
			continue
		var removed: float = 0.0
		for l: int in piece:
			removed += _occupancy(values[grid[l]])
		removed *= _litres_per_point()
		if removed > max_litres:
			continue
		for l: int in piece:
			values[grid[l]] = limit
		result.loose_litres += removed
		result.loose_pieces += 1


## Removes any shape given as a signed-distance function (Callable(Vector3) -> float).
## Used to hollow out the space the specimen occupies.
func subtract_shape(center: Vector3, reach: float, shape_distance: Callable) -> IceCarveResult:
	return _subtract(center, reach, shape_distance)


## Wears down ice that sticks out into the air (fins, spikes, sharp ridges
## between chips): each pass moves every listed point (flat indices, none on
## the grid's outer faces) towards the average of its 6 neighbours, but only
## ever towards air. Flat or hollow surfaces stay as they are, so repeating it
## never digs further on its own. Visits points in list order, the same on
## every PC. Returns the litres worn away.
func smooth_bumps(indices: PackedInt32Array, passes: int) -> float:
	var limit: float = CLAMP_CELLS * cell_size
	var sx: int = points.x
	var sxy: int = points.x * points.y
	var removed: float = 0.0
	for pass_i: int in passes:
		for i: int in indices:
			var v: float = values[i]
			var avg: float = (values[i - 1] + values[i + 1] + values[i - sx] + values[i + sx]
					+ values[i - sxy] + values[i + sxy]) / 6.0
			if avg <= v:
				continue
			var new_value: float = minf(avg, limit)
			values[i] = new_value
			removed += _occupancy(v) - _occupancy(new_value)
	return removed * _litres_per_point()


## True if flat index i is not on the grid's outer faces (has all 6 neighbours).
func is_inner_point(i: int) -> bool:
	var x: int = i % points.x
	var y: int = (i / points.x) % points.y
	var z: int = i / (points.x * points.y)
	return x > 0 and y > 0 and z > 0 and x < points.x - 1 and y < points.y - 1 and z < points.z - 1


## How far a chip's edges are rounded into the dug ice around it (op.blend,
## capped at the stored distance range: beyond it values are clamped, so a
## wider blend would also round off untouched ice).
func blend_width(op: CarveOp) -> float:
	return clampf(op.blend, 0.0, CLAMP_CELLS * cell_size)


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


# blend > 0 rounds the creases where the shape meets dug ice (CarveBrush.blend_max).
# Changed points that end within `band` of the surface are added to `near`.
func _subtract(center: Vector3, reach: float, shape_distance: Callable, blend: float = 0.0,
		band: float = 0.0, near: PackedInt32Array = PackedInt32Array()) -> IceCarveResult:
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
				var cut: float = CarveBrush.blend_max(old, -shape_d, blend if old > -limit else 0.0)
				if cut > old:
					var new_value: float = minf(cut, limit)
					values[idx] = new_value
					removed += _occupancy(old) - _occupancy(new_value)
					if new_value < band and new_value > -band and is_inner_point(idx):
						near.append(idx)
	result.litres = removed * _litres_per_point()
	return result


## How much of a grid point's little cube counts as ice (0..1), smooth across the surface.
func _occupancy(v: float) -> float:
	return clampf(0.5 - v / cell_size, 0.0, 1.0)


func _litres_per_point() -> float:
	return cell_size * cell_size * cell_size * LITRES_PER_CUBIC_METRE
