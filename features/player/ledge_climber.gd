class_name LedgeClimber
## Pure helper: finds where a CharacterBody3D can climb to when a wall blocks it
## (small steps walked up automatically, chest-high ledges climbed with jump).
## Only asks the physics "would the body fit here?" at points along the way,
## so it never moves the body itself. Sweeping the body with test_move() did the
## same but cost up to 30 ms a search in rough ice (BUGS B-005, B-006, B-052).

## Points checked along a path are at most this far apart (m), well under the
## body's radius, so nothing fits in between.
const CHECK_SPACING: float = 0.15
## The body is checked this much slimmer (m): touching a wall isn't overlap.
const SLACK: float = 0.012


## Returns the global position the body can climb to by going up at most
## `max_height` and then `ahead` metres along `dir`, landing on a floor.
## With `need_floor` false (climbing with jump) it may go over a thin wall
## and drop down the other side. Returns `body.global_position` unchanged
## when there is no such ledge. `shape_node` = the body's capsule.
static func find_climb(body: CharacterBody3D, shape_node: CollisionShape3D, dir: Vector3, max_height: float,
		need_floor: bool = true, ahead: float = 0.4, step: float = 0.05) -> Vector3:
	var start: Vector3 = body.global_position
	dir = Vector3(dir.x, 0.0, dir.z).normalized()
	var query: PhysicsShapeQueryParameters3D = _slim_query(body, shape_node)
	if dir == Vector3.ZERO or _fits(shape_node, query, start + dir * 0.1):
		return start  # nothing in the way
	# Cheap early-outs first (BUGS B-006): this runs while you press against a wall.
	var top: Vector3 = start + Vector3.UP * max_height
	if not _path_fits(shape_node, query, start, top):
		return start  # ceiling or overhang within reach
	if not _path_fits(shape_node, query, top, top + dir * ahead):
		return start  # the wall is taller than we can climb
	# There is a ledge: find the lowest height where we can move forward.
	var h: float = step
	while h <= max_height + 0.001:
		var raised: Vector3 = start + Vector3.UP * h
		var over: Vector3 = raised + dir * ahead
		if _path_fits(shape_node, query, raised, over):
			if not need_floor or not _path_fits(shape_node, query, over, over + Vector3.DOWN * (h + 0.1)):
				return over  # there is a floor to land on
			return start
		h += step
	return start


# The body's capsule, SLACK slimmer all round, against everything it collides with.
static func _slim_query(body: CharacterBody3D, shape_node: CollisionShape3D) -> PhysicsShapeQueryParameters3D:
	var full: CapsuleShape3D = shape_node.shape as CapsuleShape3D
	var slim: CapsuleShape3D = CapsuleShape3D.new()
	slim.radius = full.radius - SLACK
	slim.height = full.height - SLACK * 2.0
	var query: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	query.shape = slim
	query.collision_mask = body.collision_mask
	query.exclude = [body.get_rid()]
	return query


# True if the body fits with its feet at `pos`.
static func _fits(shape_node: CollisionShape3D, query: PhysicsShapeQueryParameters3D, pos: Vector3) -> bool:
	query.transform = Transform3D(Basis.IDENTITY, pos + shape_node.position)
	return shape_node.get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()


# True if the body fits everywhere between `from` (not checked) and `to`.
static func _path_fits(shape_node: CollisionShape3D, query: PhysicsShapeQueryParameters3D, from: Vector3, to: Vector3) -> bool:
	var count: int = maxi(1, ceili(from.distance_to(to) / CHECK_SPACING))
	for i: int in range(1, count + 1):
		if not _fits(shape_node, query, from.lerp(to, float(i) / count)):
			return false
	return true


## Seconds a climb of `height` metres takes, given the time for a full mantle.
static func climb_duration(height: float, max_height: float, full_time: float) -> float:
	return maxf(0.06, full_time * clampf(height / maxf(max_height, 0.01), 0.0, 1.0))
