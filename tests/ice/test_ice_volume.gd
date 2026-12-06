extends TestCase
## Ice data, carving and meshing (features/ice/).


func _block() -> IceVolume:
	var v: IceVolume = IceVolume.new()
	v.setup(Vector3(1.0, 1.0, 1.0), 0.04, 2)
	return v


func test_fresh_block_volume() -> void:
	check_near(_block().total_litres(), 1000.0, 15.0, "1 m cube holds about 1000 L")


func test_sphere_litres_match_math() -> void:
	var v: IceVolume = _block()
	var r: float = 0.2
	var result: IceCarveResult = v.carve(CarveOp.create(Vector3(0.5, 0.5, 0.5), r, 0.0, 1))
	var expected: float = 4.0 / 3.0 * PI * r * r * r * 1000.0
	check_near(result.litres, expected, expected * 0.03, "smooth sphere carve within 3 % of 4/3 pi r^3")
	check_near(v.total_litres(), 1000.0 - result.litres, 15.0, "total drops by what was carved")


func test_carve_is_deterministic() -> void:
	var a: IceVolume = _block()
	var b: IceVolume = _block()
	var op: CarveOp = CarveOp.create(Vector3(0.3, 1.0, 0.4), 0.12, 0.4, 777)
	a.carve(op)
	b.carve(CarveOp.from_dict(op.to_dict()))
	check(a.values == b.values, "same op (even after network round trip) gives identical ice")


func test_rough_chip_is_not_a_sphere() -> void:
	var smooth: IceVolume = _block()
	var rough: IceVolume = _block()
	smooth.carve(CarveOp.create(Vector3(0.5, 1.0, 0.5), 0.12, 0.0, 5))
	rough.carve(CarveOp.create(Vector3(0.5, 1.0, 0.5), 0.12, 0.5, 5))
	check(smooth.values != rough.values, "roughness changes the chip shape")


func test_carving_air_removes_nothing() -> void:
	var v: IceVolume = _block()
	var result: IceCarveResult = v.carve(CarveOp.create(Vector3(0.5, 3.0, 0.5), 0.1, 0.3, 1))
	check_near(result.litres, 0.0, 0.0001, "no ice up in the air")


func test_bytes_round_trip() -> void:
	var v: IceVolume = _block()
	v.carve(CarveOp.create(Vector3(0.5, 1.0, 0.5), 0.15, 0.3, 9))
	var copy: IceVolume = _block()
	check(copy.from_bytes(v.to_bytes()), "loads")
	check(copy.values == v.values, "identical after save/load")


func test_bytes_wrong_size_rejected() -> void:
	var small: IceVolume = IceVolume.new()
	small.setup(Vector3(0.5, 0.5, 0.5), 0.04, 2)
	check(not _block().from_bytes(small.to_bytes()), "refuses ice from a different block size")


func test_mesher_builds_surface() -> void:
	var v: IceVolume = _block()
	var arrays: Array = IceMesher.build_chunk(v, Vector3i(0, 0, 0), 8)
	check(not arrays.is_empty(), "corner chunk has surface")
	var empty: Array = IceMesher.build_chunk(v, Vector3i(1, 1, 1), 8)
	check(empty.is_empty(), "chunk fully inside ice has no surface")


func test_frost_marks_fresh_cuts() -> void:
	var v: IceVolume = _block()
	v.carve(CarveOp.create(Vector3(0.5, 1.0, 0.5), 0.2, 0.0, 1))
	var chunk: Vector3i = Vector3i(13 / 8 + 0, 26 / 8, 13 / 8)  # around (0.5, 0.9, 0.5)
	var arrays: Array = IceMesher.build_chunk(v, chunk, 8)
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var max_frost: float = 0.0
	for c: Color in colors:
		max_frost = maxf(max_frost, c.r)
	check(max_frost > 0.9, "cut surface is frosted")
