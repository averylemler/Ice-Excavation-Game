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
				var keys: Dictionary[Vector3i, bool] = {}
				for t: int in range(0, idx.size(), 3):
					keys[_key(idx[t], idx[t + 1], idx[t + 2])] = true
				for t: int in range(0, idx.size(), 3):
					if keys.has(_key(idx[t], idx[t + 2], idx[t + 1])):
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
	var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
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
