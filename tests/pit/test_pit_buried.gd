extends TestCase
## Buried find hollows are drawn only near the camera (BUGS B-018):
## PitMeshQueue.is_buried() must say yes only when all of a chunk's air is
## inside a find's box and below the surface.

const CELL: float = 0.06
const CHUNK: int = 16


# A solid region one chunk big (plus margin), with a small pocket of air
# around `pocket` (pit space).
func _region(pocket: Vector3, surface_y: float) -> PitRegion:
	var r: PitRegion = PitRegion.new()
	r.cell_size = CELL
	r.padding_cells = 0
	r.points = Vector3i.ONE * (CHUNK + 5)
	r.origin = Vector3.ZERO
	r.surface_y = surface_y
	r.values.resize(r.points.x * r.points.y * r.points.z)
	r.values.fill(-3.0 * CELL)
	for z: int in r.points.z:
		for y: int in r.points.y:
			for x: int in r.points.x:
				if (Vector3(x, y, z) * CELL).distance_to(pocket) < 0.2:
					r.values[r.index(x, y, z)] = 3.0 * CELL
	return r


func test_a_hollow_inside_its_find_box_is_buried() -> void:
	var pocket: Vector3 = Vector3.ONE * 0.6
	var r: PitRegion = _region(pocket, 10.0)
	var box: Array[AABB] = [AABB(pocket - Vector3.ONE * 0.3, Vector3.ONE * 0.6)]
	check(PitMeshQueue.is_buried(r, Vector3i.ONE * 2, CHUNK, box), "hollow inside its box is buried")


func test_dug_air_outside_the_boxes_is_not_buried() -> void:
	var pocket: Vector3 = Vector3.ONE * 0.6
	var r: PitRegion = _region(pocket, 10.0)
	var small: Array[AABB] = [AABB(pocket - Vector3.ONE * 0.05, Vector3.ONE * 0.1)]
	check(not PitMeshQueue.is_buried(r, Vector3i.ONE * 2, CHUNK, small), "air sticking out of the box = dug, drawn always")
	var none: Array[AABB] = []
	check(not PitMeshQueue.is_buried(r, Vector3i.ONE * 2, CHUNK, none), "no find boxes = drawn always")


func test_chunks_at_the_surface_are_never_buried() -> void:
	var pocket: Vector3 = Vector3.ONE * 0.6
	var r: PitRegion = _region(pocket, 0.8)  # surface runs through the chunk
	var box: Array[AABB] = [AABB(pocket - Vector3.ONE * 0.3, Vector3.ONE * 0.6)]
	check(not PitMeshQueue.is_buried(r, Vector3i.ONE * 2, CHUNK, box), "surface chunk is drawn always")
