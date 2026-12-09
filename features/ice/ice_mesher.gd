class_name IceMesher
extends RefCounted
## Turns one chunk of the ice grid into a smooth triangle mesh ("surface nets").
## Pure function: reads an IceVolume, returns arrays. No nodes, no state, so it
## can later run on a worker thread or be swapped for a C++ version with the
## same signature.
##
## How it works: every grid cell whose 8 corners are not all ice or all air
## gets ONE vertex, placed at the average of where the surface crosses its
## edges. Every grid edge that crosses the surface becomes a quad joining the
## 4 cells around that edge. Normals come from the SDF gradient.
##
## Vertex colour red channel = "frost": 0 on the original outer faces of the
## block, 1 on freshly cut surfaces (the shader makes cuts cloudy/white).
## Green channel = IceVolume.layer_shade() (0 for a plain IceVolume; deeper
## pit layers are tinted bluer by the shader).
## Blue channel = how open the surface is (1 open, 0 deep crease; _openness),
## so chip edges and pockets get less sky light and read as 3D.

## The 12 edges of a cell, as pairs of corner numbers (corner bit = x | y<<1 | z<<2).
const EDGES: Array[Vector2i] = [
	Vector2i(0, 1), Vector2i(2, 3), Vector2i(4, 5), Vector2i(6, 7),
	Vector2i(0, 2), Vector2i(1, 3), Vector2i(4, 6), Vector2i(5, 7),
	Vector2i(0, 4), Vector2i(1, 5), Vector2i(2, 6), Vector2i(3, 7),
]
## No "far from the surface" early-out: chips (noise) and loose-piece removal
## leave values that are not true distances, so a point at full air can sit
## right next to ice. Skipping by one corner left holes (BUGS B-007).
## Frost fades in between these depths below the original surface (in cells).
const FROST_START_CELLS: float = 0.25
const FROST_FULL_CELLS: float = 1.0
## Crease test steps out along the normal: (distance in cells, weight). Kept
## within the 2-cell margin the pit copies around each chunk (PitMeshQueue)
## and the 3-cell value clamp, so it is exact there.
const CREASE_STEPS: Array[Vector2] = [Vector2(1.0, 0.5), Vector2(2.0, 0.5)]
## How strongly a crease darkens (1 = as computed). The shader's
## crease_strength (ice_material.tres) is the look-tuning knob.
const CREASE_GAIN: float = 1.6
## Walk collision uses every WALK_STRIDE-th grid point (see build_walk_faces).
const WALK_STRIDE: int = 2


## Builds mesh arrays for one chunk. Returns an empty Array if the chunk has no surface.
## Result format: Mesh.ARRAY_MAX-sized array for ArrayMesh.add_surface_from_arrays.
static func build_chunk(volume: IceVolume, chunk: Vector3i, chunk_cells: int) -> Array:
	return _build_cells(volume, chunk * chunk_cells, chunk_cells)


## Same as build_chunk, for a chunk starting at grid point c0 of `volume`
## (used by the pit, which meshes a small copied region around each chunk).
## The volume must hold points c0 - 1 .. c0 + chunk_cells.
static func build_region(volume: IceVolume, c0: Vector3i, chunk_cells: int) -> Array:
	return _build_cells(volume, c0, chunk_cells)


## Collision triangles for the player to walk on, from the same surface at
## WALK_STRIDE times coarser resolution (about 4x fewer triangles). Rough,
## dense collision made walking next to a find very slow (BUGS B-006).
## Neighbouring chunks share the coarse grid, so their edges line up.
static func build_walk_faces(volume: IceVolume, chunk: Vector3i, chunk_cells: int) -> PackedVector3Array:
	return build_walk_region(volume, chunk * chunk_cells, chunk_cells)


## Same as build_walk_faces, for a chunk starting at grid point c0_points.
## c0_points must be even so neighbouring chunks share the coarse grid, and
## the volume must hold points c0_points - 2 .. c0_points + chunk_cells + 2.
static func build_walk_region(volume: IceVolume, c0_points: Vector3i, chunk_cells: int) -> PackedVector3Array:
	var coarse_points: Vector3i = (volume.points - Vector3i.ONE) / WALK_STRIDE + Vector3i.ONE
	var c0: Vector3i = c0_points / WALK_STRIDE
	var cells: int = maxi(1, chunk_cells / WALK_STRIDE)
	var k_lo: Vector3i = (c0 - Vector3i.ONE).max(Vector3i.ZERO)
	var k_hi: Vector3i = (c0 + Vector3i.ONE * (cells + 1)).min(coarse_points - Vector3i.ONE)  # inclusive
	var coarse: IceVolume = IceVolume.new()
	coarse.block_size = volume.block_size
	coarse.cell_size = volume.cell_size * WALK_STRIDE
	coarse.padding_cells = 0
	coarse.points = k_hi - k_lo + Vector3i.ONE
	coarse.origin = volume.origin + Vector3(k_lo * WALK_STRIDE) * volume.cell_size
	coarse.values.resize(coarse.points.x * coarse.points.y * coarse.points.z)
	# Each coarse point takes the more solid of its fine point and the one
	# above it (not just one of them): a floor one fine cell thick would
	# otherwise vanish from the walk collision and let players drop into the
	# ice (BUGS B-017). Only vertical, so walls don't get fatter (that made
	# walking in dug holes slower). The pair only looks up, so every chunk
	# computes the same coarse values from its own padded copy.
	var last_y: int = volume.points.y - 1
	var i: int = 0
	for z: int in coarse.points.z:
		for y: int in coarse.points.y:
			var fy: int = (k_lo.y + y) * WALK_STRIDE
			var row: int = volume.index(k_lo.x * WALK_STRIDE, fy, (k_lo.z + z) * WALK_STRIDE)
			var up: int = volume.index(k_lo.x * WALK_STRIDE, mini(fy + 1, last_y), (k_lo.z + z) * WALK_STRIDE)
			for x: int in coarse.points.x:
				coarse.values[i] = minf(volume.values[row + x * WALK_STRIDE], volume.values[up + x * WALK_STRIDE])
				i += 1
	var arrays: Array = _build_cells(coarse, c0 - k_lo, cells)
	return PackedVector3Array() if arrays.is_empty() else collision_faces(arrays)


static func _build_cells(volume: IceVolume, c0: Vector3i, chunk_cells: int) -> Array:
	var cells: Vector3i = volume.cell_count()
	# Vertices are needed for cells one beyond the chunk's low side (shared quads).
	var v_lo: Vector3i = (c0 - Vector3i.ONE).max(Vector3i.ZERO)
	var v_hi: Vector3i = (c0 + Vector3i.ONE * chunk_cells).min(cells)  # exclusive
	var dims: Vector3i = v_hi - v_lo
	if dims.x <= 0 or dims.y <= 0 or dims.z <= 0:
		return []
	var vert_of_cell: PackedInt32Array = PackedInt32Array()
	vert_of_cell.resize(dims.x * dims.y * dims.z)
	vert_of_cell.fill(-1)

	var positions: PackedVector3Array = PackedVector3Array()
	var normals: PackedVector3Array = PackedVector3Array()
	var colors: PackedColorArray = PackedColorArray()
	var vals: PackedFloat32Array = volume.values
	var sx: int = volume.points.x
	var sxy: int = volume.points.x * volume.points.y
	var h: float = volume.cell_size
	var corner: PackedFloat32Array = PackedFloat32Array()
	corner.resize(8)

	# Pass 1: one vertex per cell that the surface passes through.
	for z: int in range(v_lo.z, v_hi.z):
		for y: int in range(v_lo.y, v_hi.y):
			for x: int in range(v_lo.x, v_hi.x):
				var base: int = x + y * sx + z * sxy
				var mask: int = 0
				for c: int in 8:
					var v: float = vals[base + (c & 1) + ((c >> 1) & 1) * sx + ((c >> 2) & 1) * sxy]
					corner[c] = v
					if v < 0.0:
						mask |= 1 << c
				if mask == 0 or mask == 255:
					continue
				var sum: Vector3 = Vector3.ZERO
				var count: int = 0
				for e: Vector2i in EDGES:
					var a: float = corner[e.x]
					var b: float = corner[e.y]
					if (a < 0.0) == (b < 0.0):
						continue
					var t: float = a / (a - b)
					var pa: Vector3 = Vector3(e.x & 1, (e.x >> 1) & 1, (e.x >> 2) & 1)
					var pb: Vector3 = Vector3(e.y & 1, (e.y >> 1) & 1, (e.y >> 2) & 1)
					sum += pa.lerp(pb, t)
					count += 1
				var local: Vector3 = volume.origin + (Vector3(x, y, z) + sum / count) * h
				var grad: Vector3 = Vector3(
					(corner[1] + corner[3] + corner[5] + corner[7]) - (corner[0] + corner[2] + corner[4] + corner[6]),
					(corner[2] + corner[3] + corner[6] + corner[7]) - (corner[0] + corner[1] + corner[4] + corner[5]),
					(corner[4] + corner[5] + corner[6] + corner[7]) - (corner[0] + corner[1] + corner[2] + corner[3]))
				var normal: Vector3 = grad.normalized() if grad.length_squared() > 0.0 else Vector3.UP
				vert_of_cell[(x - v_lo.x) + dims.x * ((y - v_lo.y) + dims.y * (z - v_lo.z))] = positions.size()
				positions.append(local)
				normals.append(normal)
				colors.append(Color(volume.frost_at(local, normal), volume.layer_shade(local),
						_openness(volume, local, normal), 1.0))
	if positions.is_empty():
		return []

	# Pass 2: one quad per surface-crossing edge owned by this chunk.
	var indices: PackedInt32Array = PackedInt32Array()
	var own_hi: Vector3i = (c0 + Vector3i.ONE * chunk_cells).min(cells)
	for z: int in range(c0.z, own_hi.z):
		for y: int in range(c0.y, own_hi.y):
			for x: int in range(c0.x, own_hi.x):
				var v0: float = vals[x + y * sx + z * sxy]
				var inside: bool = v0 < 0.0
				# +X edge: cells around it differ in y and z.
				if y > 0 and z > 0 and inside != (vals[x + 1 + y * sx + z * sxy] < 0.0):
					_quad(indices, positions, normals, colors, vert_of_cell, v_lo, dims, Vector3(1, 0, 0) if inside else Vector3(-1, 0, 0),
						Vector3i(x, y - 1, z - 1), Vector3i(x, y, z - 1), Vector3i(x, y, z), Vector3i(x, y - 1, z))
				# +Y edge: cells differ in x and z.
				if x > 0 and z > 0 and inside != (vals[x + (y + 1) * sx + z * sxy] < 0.0):
					_quad(indices, positions, normals, colors, vert_of_cell, v_lo, dims, Vector3(0, 1, 0) if inside else Vector3(0, -1, 0),
						Vector3i(x - 1, y, z - 1), Vector3i(x, y, z - 1), Vector3i(x, y, z), Vector3i(x - 1, y, z))
				# +Z edge: cells differ in x and y.
				if x > 0 and y > 0 and inside != (vals[x + y * sx + (z + 1) * sxy] < 0.0):
					_quad(indices, positions, normals, colors, vert_of_cell, v_lo, dims, Vector3(0, 0, 1) if inside else Vector3(0, 0, -1),
						Vector3i(x - 1, y - 1, z), Vector3i(x, y - 1, z), Vector3i(x, y, z), Vector3i(x - 1, y, z))
	if indices.is_empty():
		return []
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = positions
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	return arrays


## Expands indexed mesh arrays into a flat triangle list for collision shapes.
static func collision_faces(arrays: Array) -> PackedVector3Array:
	var positions: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var faces: PackedVector3Array = PackedVector3Array()
	faces.resize(indices.size())
	for i: int in indices.size():
		faces[i] = positions[indices[i]]
	return faces


static func _quad(indices: PackedInt32Array, positions: PackedVector3Array, normals: PackedVector3Array,
		colors: PackedColorArray, vert_of_cell: PackedInt32Array, v_lo: Vector3i, dims: Vector3i, outward: Vector3,
		ca: Vector3i, cb: Vector3i, cc: Vector3i, cd: Vector3i) -> void:
	var ia: int = vert_of_cell[_local(ca, v_lo, dims)]
	var ib: int = vert_of_cell[_local(cb, v_lo, dims)]
	var ic: int = vert_of_cell[_local(cc, v_lo, dims)]
	var id: int = vert_of_cell[_local(cd, v_lo, dims)]
	if ia < 0 or ib < 0 or ic < 0 or id < 0:
		return  # cannot happen for a valid grid; skip rather than crash
	# Godot treats clockwise triangles (seen from the front) as front faces.
	# The winding comes from the grid (cell coords), never from the vertex
	# positions: on a folded quad the old position test picked the wrong side,
	# both triangles were culled and you could see through the ice (B-007).
	var g: Vector3 = Vector3(ca)
	if (Vector3(cc) - g).cross(Vector3(cb) - g).dot(outward) < 0.0:
		var t: int = ib
		ib = id
		id = t
	# Split along the diagonal whose two triangles both face the way the
	# surface does (a fold along the other one would hide a triangle).
	var n: Vector3 = normals[ia] + normals[ib] + normals[ic] + normals[id]
	var pa: Vector3 = positions[ia]
	var pb: Vector3 = positions[ib]
	var pc: Vector3 = positions[ic]
	var pd: Vector3 = positions[id]
	var tris: PackedInt32Array = PackedInt32Array([ia, ib, ic, ia, ic, id])
	if minf(_facing(pa, pb, pc, n), _facing(pa, pc, pd, n)) < minf(_facing(pa, pb, pd, n), _facing(pb, pc, pd, n)):
		tris = PackedInt32Array([ia, ib, id, ib, ic, id])
	indices.append_array(tris)
	# Rare folds where neither split works: also add the back of the
	# triangle that faces away, so it can't show as a hole. The triangle that
	# faces away gets its own vertices with flipped normals: it can be seen
	# through the clear ice, and with the surface's normals it was lit from
	# behind and showed as a dark shard (BUGS B-017).
	for t: int in [0, 3]:
		if _facing(positions[tris[t]], positions[tris[t + 1]], positions[tris[t + 2]], n) < 0.0:
			var at: int = indices.size() - 6 + t
			indices.append_array([tris[t], tris[t + 2], tris[t + 1]])
			for k: int in 3:
				var src: int = tris[t + k]
				indices[at + k] = positions.size()
				positions.append(positions[src])
				normals.append(-normals[src])
				colors.append(colors[src])


# How open the surface at p is (1 = flat or bulging, 0 = deep crease): a
# signed-distance ambient occlusion test, two steps out along the normal.
# On a flat face the ice is exactly that far away; in a crease or pocket it is
# closer. Becomes vertex colour blue (the shader darkens sky light there).
static func _openness(volume: IceVolume, p: Vector3, normal: Vector3) -> float:
	var h: float = volume.cell_size
	var occ: float = 0.0
	for step: Vector2 in CREASE_STEPS:  # (distance in cells, weight)
		var d: float = step.x * h
		occ += step.y * maxf(d - volume.sample(p + normal * d), 0.0) / d
	return clampf(1.0 - occ * CREASE_GAIN, 0.0, 1.0)


# How well the clockwise triangle a, b, c faces along n (cosine; < 0 = away).
static func _facing(a: Vector3, b: Vector3, c: Vector3, n: Vector3) -> float:
	var face: Vector3 = (c - a).cross(b - a)
	var len2: float = face.length_squared() * n.length_squared()
	return face.dot(n) / sqrt(len2) if len2 > 0.0 else 0.0


static func _local(cell: Vector3i, v_lo: Vector3i, dims: Vector3i) -> int:
	var l: Vector3i = cell - v_lo
	return l.x + dims.x * (l.y + dims.y * l.z)
