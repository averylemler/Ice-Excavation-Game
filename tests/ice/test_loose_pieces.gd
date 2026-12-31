extends TestCase
## Small free-floating ice pieces are collected (features/ice/ice_volume.gd
## remove_loose_pieces). Avery's playtest: leftover slivers + lag.


## A 1 m block with a big hollow dug into the top, and a free-floating piece
## of `size` grid points per side placed in the middle of the hollow.
func _block_with_island(size: int) -> IceVolume:
	var v: IceVolume = IceVolume.new()
	v.setup(Vector3(1.0, 1.0, 1.0), 0.04, 2)
	v.carve(CarveOp.create(Vector3(0.5, 0.75, 0.5), 0.3, 0.0, 1))
	var c: Vector3i = Vector3i(((Vector3(0.5, 0.75, 0.5) - v.origin) / v.cell_size).round())
	for z: int in size:
		for y: int in size:
			for x: int in size:
				v.values[v.index(c.x + x, c.y + y, c.z + z)] = -0.02
	return v


func _nearby_chip() -> CarveOp:
	# A small chip in the hollow next to the island (does not touch the island).
	return CarveOp.create(Vector3(0.5, 0.75, 0.36), 0.03, 0.0, 2)


func test_small_island_is_collected() -> void:
	var v: IceVolume = _block_with_island(2)
	var before: float = v.total_litres()
	var result: IceCarveResult = v.carve(_nearby_chip(), 3.0, 6)
	check_eq(result.loose_pieces, 1, "one loose piece collected")
	check(result.loose_litres > 0.1, "it counts as litres (%.2f L)" % result.loose_litres)
	check_near(before - v.total_litres(), result.total_litres(), 0.05, "total drops by chip + loose piece")


func test_big_free_piece_is_left_alone() -> void:
	var v: IceVolume = _block_with_island(4)
	var result: IceCarveResult = v.carve(_nearby_chip(), 0.5, 6)
	check_eq(result.loose_pieces, 0, "pieces over the limit stay for the player to break up")


func test_main_block_is_never_collected() -> void:
	var v: IceVolume = IceVolume.new()
	v.setup(Vector3(1.0, 1.0, 1.0), 0.04, 2)
	var result: IceCarveResult = v.carve(CarveOp.create(Vector3(0.5, 1.0, 0.5), 0.09, 0.25, 3), 1000.0, 3)
	check_eq(result.loose_pieces, 0, "the block itself is attached (reaches the edge of the search)")
	check(v.total_litres() > 900.0, "block still there")


func test_loose_removal_is_deterministic() -> void:
	var a: IceVolume = _block_with_island(2)
	var b: IceVolume = _block_with_island(2)
	a.carve(_nearby_chip(), 3.0, 6)
	b.carve(CarveOp.from_dict(_nearby_chip().to_dict()), 3.0, 6)
	check(a.values == b.values, "same result on every PC")


func test_long_dig_leaves_one_piece() -> void:
	# Many overlapping hits, like a player digging into a face.
	var v: IceVolume = IceVolume.new()
	v.setup(Vector3(1.0, 1.0, 1.0), 0.04, 2)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 11
	for i: int in 120:
		var p: Vector3 = Vector3(rng.randf_range(0.2, 0.8), rng.randf_range(0.2, 0.8), rng.randf_range(0.6, 1.0))
		v.carve(CarveOp.create(p, 0.09, 0.25, i + 10), 3.0, 3)
	check_eq(_islands(v), 1, "no floating slivers left behind")


func _islands(v: IceVolume) -> int:
	var seen: PackedByteArray = PackedByteArray()
	seen.resize(v.values.size())
	var count: int = 0
	var stack: PackedInt32Array = PackedInt32Array()
	var sx: int = v.points.x
	var sxy: int = v.points.x * v.points.y
	for start: int in v.values.size():
		if seen[start] == 1 or v.values[start] >= 0.0:
			continue
		count += 1
		seen[start] = 1
		stack.append(start)
		while not stack.is_empty():
			var i: int = stack[stack.size() - 1]
			stack.resize(stack.size() - 1)
			for n: int in [i + 1, i - 1, i + sx, i - sx, i + sxy, i - sxy]:
				if seen[n] == 0 and v.values[n] < 0.0:
					seen[n] = 1
					stack.append(n)
	return count


func test_a_ledge_held_only_by_the_edge_of_the_search_box_stays() -> void:
	# The search box's outer points are visited first. A ledge joined to the
	# rest of the ice only through one of them was taken for a loose piece
	# and vanished (BUGS B-071).
	var v: IceVolume = IceVolume.new()
	v.setup(Vector3.ONE * 0.4, 0.04, 2)
	v.values.fill(IceVolume.CLAMP_CELLS * v.cell_size)
	for x: int in range(4, 8):
		v.values[v.index(x, 6, 6)] = -0.02
	var box: IceCarveResult = IceCarveResult.new()
	box.min_point = Vector3i(4, 3, 3)
	box.max_point = Vector3i(9, 9, 9)
	v.remove_loose_pieces(box, 3.0)
	check_eq(box.loose_pieces, 0, "a ledge that leaves the search box is not loose")
	check(v.values[v.index(5, 6, 6)] < 0.0, "and it is still there")
