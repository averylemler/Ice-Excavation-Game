extends SceneTree
## Ice tech spike benchmark (Milestone 1 task 4). Measures carve + remesh time
## on a Tier 1 block. Run: godot --headless --path . -s res://tools/bench_ice.gd

const BLOCK: Vector3 = Vector3(1.5, 1.5, 1.5)
const CELL: float = 0.04
const CHUNK: int = 8


func _initialize() -> void:
	var vol: IceVolume = IceVolume.new()
	var t0: int = Time.get_ticks_usec()
	vol.setup(BLOCK, CELL, 2)
	print("setup %d points: %.1f ms" % [vol.values.size(), (Time.get_ticks_usec() - t0) / 1000.0])
	var chunks: Vector3i = Vector3i((Vector3(vol.cell_count()) / CHUNK).ceil())
	t0 = Time.get_ticks_usec()
	var tris: int = 0
	for z: int in chunks.z:
		for y: int in chunks.y:
			for x: int in chunks.x:
				var arr: Array = IceMesher.build_chunk(vol, Vector3i(x, y, z), CHUNK)
				if not arr.is_empty():
					tris += (arr[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
	print("full mesh %d chunks, %d tris: %.1f ms" % [chunks.x * chunks.y * chunks.z, tris, (Time.get_ticks_usec() - t0) / 1000.0])
	for radius: float in [0.08, 0.112, 0.2]:
		var carve_ms: float = 0.0
		var mesh_ms: float = 0.0
		var n_chunks: int = 0
		var litres: float = 0.0
		for i: int in 20:
			var op: CarveOp = CarveOp.create(Vector3(0.2 + i * 0.05, 1.5, 0.75), radius, 0.35, i)
			t0 = Time.get_ticks_usec()
			var res: IceCarveResult = vol.carve(op)
			carve_ms += (Time.get_ticks_usec() - t0) / 1000.0
			litres += res.litres
			var lo: Vector3i = ((res.min_point - Vector3i.ONE) / CHUNK).max(Vector3i.ZERO)
			var hi: Vector3i = ((res.max_point) / CHUNK).min(chunks - Vector3i.ONE)
			t0 = Time.get_ticks_usec()
			for z: int in range(lo.z, hi.z + 1):
				for y: int in range(lo.y, hi.y + 1):
					for x: int in range(lo.x, hi.x + 1):
						IceMesher.build_chunk(vol, Vector3i(x, y, z), CHUNK)
						n_chunks += 1
			mesh_ms += (Time.get_ticks_usec() - t0) / 1000.0
		print("radius %.3f: carve %.2f ms, remesh %.2f ms (%.1f chunks), %.2f L per hit" % [radius, carve_ms / 20, mesh_ms / 20, n_chunks / 20.0, litres / 20])
	quit()
