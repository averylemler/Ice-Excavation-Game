class_name GuidePath
## The polar bear's way over the top of the pit while it leads the player:
## around mounds, dug holes and things standing in camp (world points, one
## height). Reads the ice only. Pure math, no nodes. Hired bears have their
## own, deeper path finding (WorkerPaths); this one stays on the surface.

## Room (m) kept around the two ends when the grid is made.
const MARGIN: float = 8.0


## Points from `from` to `to`, both included. `obstacles` are circles (x, z,
## radius) in world space. If there is no way, the points lead as near as
## they can.
static func find(from: Vector3, to: Vector3, terrain: PitTerrain, mounds: Array[AABB],
		obstacles: Array[Vector3], config: GuideConfig) -> PackedVector3Array:
	var grid: AStarGrid2D = _grid(from, to, terrain, mounds, obstacles, config)
	var a: Vector2i = _cell(from, config)
	var b: Vector2i = _cell(to, config)
	grid.set_point_solid(a, false)
	var cells: Array[Vector2i] = grid.get_id_path(a, b, true)
	var out: PackedVector3Array = PackedVector3Array([from])
	var at: int = 0
	while at < cells.size() - 1:  # straight on as far as the way is clear
		var next: int = at + 1
		while next + 1 < cells.size() and _clear(grid, cells[at], cells[next + 1]):
			next += 1
		at = next
		out.append(Vector3(cells[at].x * config.path_cell, to.y, cells[at].y * config.path_cell))
	if not cells.is_empty() and cells[cells.size() - 1] == b:
		out[out.size() - 1] = to
		if out.size() == 1:
			out = PackedVector3Array([from, to])
	return out


## True if a bear can stand at `at` (world).
static func is_free(at: Vector3, terrain: PitTerrain, mounds: Array[AABB], obstacles: Array[Vector3],
		config: GuideConfig) -> bool:
	for o: Vector3 in obstacles:
		if Vector2(at.x - o.x, at.z - o.y).length() < o.z:
			return false
	var p: Vector3 = terrain.to_local(at)
	var top: float = terrain.surface_y()
	for mound: AABB in mounds:
		if PitMounds.height_at(p.x, p.z, mound) > config.mound_height:
			return false
	if PitOutline.distance(terrain.config, p.x, p.z) > -0.3:
		return true  # snow outside the rim
	return terrain.sample(Vector3(p.x, top - config.hole_depth, p.z)) < 0.0  # ice under its feet


static func _grid(from: Vector3, to: Vector3, terrain: PitTerrain, mounds: Array[AABB],
		obstacles: Array[Vector3], config: GuideConfig) -> AStarGrid2D:
	var grid: AStarGrid2D = AStarGrid2D.new()
	var room: Vector2i = Vector2i.ONE * ceili(MARGIN / config.path_cell)
	var a: Vector2i = _cell(from, config)
	var b: Vector2i = _cell(to, config)
	var lo: Vector2i = a.min(b) - room
	grid.region = Rect2i(lo, a.max(b) + room - lo + Vector2i.ONE)
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.update()
	for x: int in range(grid.region.position.x, grid.region.end.x):
		for z: int in range(grid.region.position.y, grid.region.end.y):
			var at: Vector3 = Vector3(x * config.path_cell, 0.0, z * config.path_cell)
			if not is_free(at, terrain, mounds, obstacles, config):
				grid.set_point_solid(Vector2i(x, z))
	return grid


static func _cell(at: Vector3, config: GuideConfig) -> Vector2i:
	return Vector2i(roundi(at.x / config.path_cell), roundi(at.z / config.path_cell))


# No blocked cell on the straight line between two cells.
static func _clear(grid: AStarGrid2D, a: Vector2i, b: Vector2i) -> bool:
	var steps: int = maxi(1, ceili(Vector2(a - b).length() * 2.0))
	for i: int in steps + 1:
		var p: Vector2 = Vector2(a).lerp(Vector2(b), float(i) / steps)
		if grid.is_point_solid(Vector2i(p.round())) and Vector2i(p.round()) != a:
			return false
	return true
