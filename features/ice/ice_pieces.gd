class_name IcePieces
## Pieces of ice inside a dense grid (IceVolume or PitRegion): splitting a grid
## into its separate pieces (6-neighbour flood fill), and copying one piece
## out into its own small padded grid. Used by saw cuts (the pit's block
## finder and ice blocks being cut smaller). Pure math on arrays.
## Must NOT know about tools, money, nodes or the network.

## Air points kept around a copied piece, so its surface can be meshed.
const PAD: int = 2


## Every separate piece of ice in `volume` (points with value < 0), as lists
## of flat indices. Pieces touching the grid's faces count too.
static func components(volume: IceVolume) -> Array[PackedInt32Array]:
	var dim: Vector3i = volume.points
	var sx: int = dim.x
	var sxy: int = dim.x * dim.y
	var state: PackedByteArray = PackedByteArray()
	state.resize(sxy * dim.z)
	var out: Array[PackedInt32Array] = []
	var stack: PackedInt32Array = PackedInt32Array()
	for start: int in state.size():
		if state[start] != 0 or volume.values[start] >= 0.0:
			continue
		var piece: PackedInt32Array = PackedInt32Array()
		state[start] = 1
		stack.append(start)
		while not stack.is_empty():
			var l: int = stack[stack.size() - 1]
			stack.resize(stack.size() - 1)
			piece.append(l)
			var x: int = l % sx
			var y: int = (l / sx) % dim.y
			var z: int = l / sxy
			for n: int in neighbours(l, x, y, z, dim):
				if state[n] == 0 and volume.values[n] < 0.0:
					state[n] = 1
					stack.append(n)
		out.append(piece)
	return out


## The up to 6 direct neighbours of flat index l (at x, y, z) inside dim.
static func neighbours(l: int, x: int, y: int, z: int, dim: Vector3i) -> PackedInt32Array:
	var sx: int = dim.x
	var sxy: int = dim.x * dim.y
	var out: PackedInt32Array = PackedInt32Array()
	if x > 0:
		out.append(l - 1)
	if x < dim.x - 1:
		out.append(l + 1)
	if y > 0:
		out.append(l - sx)
	if y < dim.y - 1:
		out.append(l + sx)
	if z > 0:
		out.append(l - sxy)
	if z < dim.z - 1:
		out.append(l + sxy)
	return out


## Copies one piece (flat indices into `volume`) into its own grid with PAD
## air points around it: the piece's points keep their values, nearby air
## keeps its value, any other ice becomes air. Returns {"origin": Vector3
## (position of the new grid's first point, in volume space), "points":
## Vector3i, "values": PackedFloat32Array, "litres": float}.
static func copy_piece(volume: IceVolume, piece: PackedInt32Array) -> Dictionary:
	var dim: Vector3i = volume.points
	var sx: int = dim.x
	var sxy: int = dim.x * dim.y
	var limit: float = IceVolume.CLAMP_CELLS * volume.cell_size
	var lo: Vector3i = dim
	var hi: Vector3i = -Vector3i.ONE
	var mine: Dictionary[int, bool] = {}
	var occupancy: float = 0.0
	for l: int in piece:
		var g: Vector3i = Vector3i(l % sx, (l / sx) % dim.y, l / sxy)
		lo = lo.min(g)
		hi = hi.max(g)
		mine[l] = true
		occupancy += clampf(0.5 - volume.values[l] / volume.cell_size, 0.0, 1.0)
	lo -= Vector3i.ONE * PAD
	hi += Vector3i.ONE * PAD
	var size: Vector3i = hi - lo + Vector3i.ONE
	var values: PackedFloat32Array = PackedFloat32Array()
	values.resize(size.x * size.y * size.z)
	values.fill(limit)
	var i: int = 0
	for z: int in size.z:
		for y: int in size.y:
			for x: int in size.x:
				var g: Vector3i = lo + Vector3i(x, y, z)
				if g.x >= 0 and g.y >= 0 and g.z >= 0 and g.x < dim.x and g.y < dim.y and g.z < dim.z:
					var l: int = g.x + sx * g.y + sxy * g.z
					var v: float = volume.values[l]
					if v >= 0.0 or mine.has(l):
						values[i] = v
				i += 1
	var cell: float = volume.cell_size
	return {"origin": volume.origin + Vector3(lo) * cell, "points": size, "values": values,
			"litres": occupancy * cell * cell * cell * IceVolume.LITRES_PER_CUBIC_METRE}
