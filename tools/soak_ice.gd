extends SceneTree
## Dev tool: simulates a long dig (many hits in a natural rhythm across the
## front face) and reports how cost grows: triangles, mesh-swap time, loose
## fragments. Run: godot --headless --path . -s res://tools/soak_ice.gd [-- <loose max litres> <roughness>]

const HITS: int = 600


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var loose_max: float = args[0].to_float() if args.size() > 0 else 3.0
	var roughness: float = args[1].to_float() if args.size() > 1 else 0.35
	print("loose max %.1f L, roughness %.2f" % [loose_max, roughness])
	var vol: IceVolume = IceVolume.new()
	vol.setup(Vector3(1.5, 1.5, 1.5), 0.04, 2)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 3
	var carve_ms: float = 0.0
	var loose_litres: float = 0.0
	var depth: PackedFloat32Array = PackedFloat32Array()
	depth.resize(64)
	depth.fill(1.5)
	for i: int in HITS:
		# Pick a spot on a 8x8 grid of the front face, hit where the ice is now.
		var cell: int = rng.randi_range(0, 63)
		var x: float = 0.2 + (cell % 8) * 0.15 + rng.randf_range(-0.05, 0.05)
		var y: float = 0.2 + (cell / 8) * 0.15 + rng.randf_range(-0.05, 0.05)
		var z: float = depth[cell]
		var op: CarveOp = CarveOp.create(Vector3(x, y, z - 0.03), 0.09, roughness, i + 1)
		var t0: int = Time.get_ticks_usec()
		var res: IceCarveResult = vol.carve(op, loose_max)
		carve_ms += (Time.get_ticks_usec() - t0) / 1000.0
		loose_litres += res.loose_litres
		depth[cell] = maxf(0.1, z - 0.06)
		if (i + 1) % 150 == 0:
			_report(vol, i + 1, carve_ms / (i + 1), loose_litres)
	quit()


func _report(vol: IceVolume, hits: int, avg_carve_ms: float, loose: float) -> void:
	var chunks: Vector3i = Vector3i((Vector3(vol.cell_count()) / 8).ceil())
	var tris: int = 0
	var t0: int = Time.get_ticks_usec()
	for z: int in chunks.z:
		for y: int in chunks.y:
			for x: int in chunks.x:
				var arr: Array = IceMesher.build_chunk(vol, Vector3i(x, y, z), 8)
				if not arr.is_empty():
					tris += (arr[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
	var mesh_ms: float = (Time.get_ticks_usec() - t0) / 1000.0
	# Cost of swapping meshes + collision in, for the chunks around the dig (main thread).
	var chunk: IceChunk = IceChunk.new()
	chunk.setup(Vector3i.ZERO, null)
	var swaps: int = 0
	t0 = Time.get_ticks_usec()
	for z: int in range(chunks.z - 3, chunks.z):
		for y: int in range(1, 4):
			for x: int in range(1, 4):
				chunk.apply_arrays(IceMesher.build_chunk(vol, Vector3i(x, y, z), 8))
				swaps += 1
	var build_and_swap_ms: float = (Time.get_ticks_usec() - t0) / 1000.0 / swaps
	print("   per chunk: build+swap %.2f ms" % build_and_swap_ms)
	chunk.free()
	print("%d hits: %d triangles, full remesh %.0f ms, avg carve %.2f ms, loose pieces collected %.1f L, %d islands" % [
		hits, tris, mesh_ms, avg_carve_ms, loose, _count_islands(vol)])


## Counts separate pieces of ice (6-connected) in the whole grid.
func _count_islands(vol: IceVolume) -> int:
	var seen: PackedByteArray = PackedByteArray()
	seen.resize(vol.values.size())
	var islands: int = 0
	var stack: PackedInt32Array = PackedInt32Array()
	var sx: int = vol.points.x
	var sxy: int = vol.points.x * vol.points.y
	for start: int in vol.values.size():
		if seen[start] == 1 or vol.values[start] >= 0.0:
			continue
		islands += 1
		stack.append(start)
		seen[start] = 1
		while not stack.is_empty():
			var i: int = stack[stack.size() - 1]
			stack.resize(stack.size() - 1)
			for n: int in [i + 1, i - 1, i + sx, i - sx, i + sxy, i - sxy]:
				if n >= 0 and n < vol.values.size() and seen[n] == 0 and vol.values[n] < 0.0:
					seen[n] = 1
					stack.append(n)
	return islands
