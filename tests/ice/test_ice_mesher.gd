extends TestCase
## Mesh quality (features/ice/ice_mesher.gd). See BUGS B-007.


func test_no_triangle_faces_into_the_ice() -> void:
	# Lots of small rough chips, like a toothpick scraping, make folded quads.
	var v: IceVolume = IceVolume.new()
	v.setup(Vector3(1.0, 1.0, 1.0), 0.04, 2)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 21
	for i: int in 300:
		var at: Vector3 = Vector3(rng.randf_range(0.25, 0.75), rng.randf_range(0.85, 1.0), rng.randf_range(0.25, 0.75))
		v.carve(CarveOp.create(at, rng.randf_range(0.05, 0.1), 0.25, i))
	var chunk_cells: int = 8
	var chunks: Vector3i = Vector3i((Vector3(v.cell_count()) / chunk_cells).ceil())
	var total: int = 0
	var away: int = 0
	for cz: int in chunks.z:
		for cy: int in chunks.y:
			for cx: int in chunks.x:
				var arrays: Array = IceMesher.build_chunk(v, Vector3i(cx, cy, cz), chunk_cells)
				if arrays.is_empty():
					continue
				var pos: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
				var nor: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
				var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
				var keys: Dictionary[String, bool] = {}
				for t: int in range(0, idx.size(), 3):
					keys[_pkey(pos[idx[t]], pos[idx[t + 1]], pos[idx[t + 2]])] = true
				for t: int in range(0, idx.size(), 3):
					if keys.has(_pkey(pos[idx[t]], pos[idx[t + 2]], pos[idx[t + 1]])):
						continue  # double-sided on purpose (a fold), never a hole
					var a: Vector3 = pos[idx[t]]
					var face: Vector3 = (pos[idx[t + 2]] - a).cross(pos[idx[t + 1]] - a)  # clockwise = front
					var n: Vector3 = nor[idx[t]] + nor[idx[t + 1]] + nor[idx[t + 2]]
					total += 1
					if face.length_squared() > 1e-12 and face.dot(n) < 0.0:
						away += 1
	Log.info(&"debug", "mesher: %d of %d triangles face into the ice" % [away, total])
	check(total > 1000, "made a mesh (%d triangles)" % total)
	check_eq(away, 0, "triangles facing into the ice with nothing covering them (seen as holes)")


# Same triangle (by corner positions) and winding gives the same key,
# whichever corner comes first. (The back of a fold has its own vertices.)
func _pkey(a: Vector3, b: Vector3, c: Vector3) -> String:
	var r: Array[Vector3i] = [Vector3i((a * 1e5).round()), Vector3i((b * 1e5).round()), Vector3i((c * 1e5).round())]
	var first: int = 0
	for i: int in 3:
		if r[i] < r[first]:
			first = i
	return "%s%s%s" % [r[first], r[(first + 1) % 3], r[(first + 2) % 3]]


# Same triangle and winding gives the same key, whichever corner comes first.
func _key(a: int, b: int, c: int) -> Vector3i:
	if a <= b and a <= c:
		return Vector3i(a, b, c)
	if b <= a and b <= c:
		return Vector3i(b, c, a)
	return Vector3i(c, a, b)


func test_rough_digging_leaves_no_holes() -> void:
	# Mesh the whole block as one chunk: a closed surface uses every triangle
	# edge exactly twice. An edge used once is the rim of a hole.
	var v: IceVolume = IceVolume.new()
	v.setup(Vector3(0.6, 0.6, 0.6), 0.04, 2)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 5
	for i: int in 200:
		var at: Vector3 = Vector3(rng.randf_range(0.15, 0.6), rng.randf_range(0.4, 0.75), rng.randf_range(0.15, 0.6))
		v.carve(CarveOp.create(at, rng.randf_range(0.04, 0.12), 0.25, 1000 + i))
	var cells: Vector3i = v.cell_count()
	var arrays: Array = IceMesher.build_chunk(v, Vector3i.ZERO, maxi(cells.x, maxi(cells.y, cells.z)))
	var raw: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var pos: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	# The facing-away half of a fold has its own copies of the vertices (with
	# flipped normals): count corners by position, not by index.
	var first_at: Dictionary[Vector3, int] = {}
	var idx: PackedInt32Array = PackedInt32Array()
	for i: int in raw:
		if not first_at.has(pos[i]):
			first_at[pos[i]] = i
		idx.append(first_at[pos[i]])
	var uses: Dictionary[Vector2i, int] = {}
	var seen: Dictionary[Vector3i, bool] = {}
	for t: int in range(0, idx.size(), 3):
		var tri: Array[int] = [idx[t], idx[t + 1], idx[t + 2]]
		tri.sort()
		if seen.has(Vector3i(tri[0], tri[1], tri[2])):
			continue  # the back side of a folded triangle, not a new surface
		seen[Vector3i(tri[0], tri[1], tri[2])] = true
		for k: int in 3:
			var a: int = idx[t + k]
			var b: int = idx[t + (k + 1) % 3]
			var e: Vector2i = Vector2i(mini(a, b), maxi(a, b))
			uses[e] = uses.get(e, 0) + 1
	var open: int = 0
	for e: Vector2i in uses:
		if uses[e] % 2 == 1:
			open += 1
	Log.info(&"debug", "mesher: %d open edges of %d" % [open, uses.size()])
	check_eq(open, 0, "edges on the rim of a hole")


func test_backs_of_folds_are_lit_from_their_own_side() -> void:
	# Avery saw dark shards in dug ice (BUGS B-017): the back added behind a
	# folded triangle shared the front's normals, so it was lit from behind.
	var v: IceVolume = IceVolume.new()
	v.setup(Vector3(1.0, 1.0, 1.0), 0.04, 2)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 21
	for i: int in 300:
		var at: Vector3 = Vector3(rng.randf_range(0.25, 0.75), rng.randf_range(0.85, 1.0), rng.randf_range(0.25, 0.75))
		v.carve(CarveOp.create(at, rng.randf_range(0.05, 0.1), 0.25, i))
	var backs: int = 0
	var dark: int = 0
	var chunks: Vector3i = Vector3i((Vector3(v.cell_count()) / 8).ceil())
	for cz: int in chunks.z:
		for cy: int in chunks.y:
			for cx: int in chunks.x:
				var arrays: Array = IceMesher.build_chunk(v, Vector3i(cx, cy, cz), 8)
				if arrays.is_empty():
					continue
				var pos: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
				var nor: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
				var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
				var fronts: Dictionary[String, bool] = {}
				for t: int in range(0, idx.size(), 3):
					fronts[_pkey(pos[idx[t]], pos[idx[t + 1]], pos[idx[t + 2]])] = true
				for t: int in range(0, idx.size(), 3):
					if not fronts.has(_pkey(pos[idx[t]], pos[idx[t + 2]], pos[idx[t + 1]])):
						continue
					var a: Vector3 = pos[idx[t]]
					var face: Vector3 = (pos[idx[t + 2]] - a).cross(pos[idx[t + 1]] - a)
					var n: Vector3 = nor[idx[t]] + nor[idx[t + 1]] + nor[idx[t + 2]]
					if face.length_squared() < 1e-12:
						continue
					backs += 1
					if face.dot(n) < 0.0:
						dark += 1
	Log.info(&"debug", "mesher: %d triangles in folds, %d lit from behind" % [backs, dark])
	check(backs > 0, "the rough carving made some folds")
	# (Per-corner normals can still disagree a little with a sliver's face.)
	check(dark * 5 <= backs, "fold triangles lit from behind: %d of %d" % [dark, backs])


func test_walk_collision_keeps_one_cell_thin_floors() -> void:
	# A floor one grid cell thick, at an odd row, must still be walkable: the
	# coarse walk grid used to read only every other point and lost it, so
	# players fell into the ice and got stuck (BUGS B-017).
	var v: IceVolume = IceVolume.new()
	v.setup(Vector3(0.64, 0.64, 0.64), 0.04, 0)
	var limit: float = v.cell_size * 3.0
	var row: int = 7
	for z: int in v.points.z:
		for y: int in v.points.y:
			for x: int in v.points.x:
				v.values[v.index(x, y, z)] = -v.cell_size * 0.5 if y == row else minf(limit, absf(y - row) * v.cell_size - v.cell_size * 0.5)
	var faces: PackedVector3Array = IceMesher.build_walk_faces(v, Vector3i.ZERO, 16)
	var near: int = 0
	for p: Vector3 in faces:
		if absf(p.y - (v.origin.y + row * v.cell_size)) < v.cell_size * 2.5:
			near += 1
	check(faces.size() > 0 and near == faces.size(), "walk collision follows the thin floor (%d of %d corners)" % [near, faces.size()])


# Vertex colour blue (openness): 1 on flat ice, lower in a pocket, so the
# shader can darken creases (ice depth and shading pass, Avery).
func test_pockets_are_less_open_than_flat_ice() -> void:
	var v: IceVolume = IceVolume.new()
	v.setup(Vector3(1.0, 1.0, 1.0), 0.04, 2)
	var pit: Vector3 = Vector3(0.5, 1.0, 0.5)
	v.carve(CarveOp.create(pit, 0.12, 0.0, 1))
	var arrays: Array = IceMesher.build_chunk(v, Vector3i.ZERO, 32)  # the whole block
	check(not arrays.is_empty(), "the block has a mesh")
	var pos: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var col: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var flat_min: float = 1.0
	var pocket_min: float = 1.0
	for i: int in pos.size():
		var flat_dist: float = Vector2(pos[i].x - pit.x, pos[i].z - pit.z).length()
		var inner: bool = minf(minf(pos[i].x, 1.0 - pos[i].x), minf(pos[i].z, 1.0 - pos[i].z)) > 0.1
		if flat_dist > 0.25 and inner and absf(pos[i].y - 1.0) < 0.03:  # (not the block's own edges)
			flat_min = minf(flat_min, col[i].b)
		elif flat_dist < 0.08 and pos[i].y < 0.95:
			pocket_min = minf(pocket_min, col[i].b)
	Log.info(&"debug", "openness: flat ice %.2f, pocket %.2f" % [flat_min, pocket_min])
	check(flat_min > 0.95, "flat ice is fully open (%.2f)" % flat_min)
	check(pocket_min < 0.9, "the bottom of a pocket is less open (%.2f)" % pocket_min)
