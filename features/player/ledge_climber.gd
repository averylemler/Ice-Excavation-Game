class_name LedgeClimber
## Pure helper: finds where a CharacterBody3D can climb to when a wall blocks it
## (small steps walked up automatically, chest-high ledges climbed with jump).
## Uses only test_move, so it never moves the body itself. See BUGS B-005.


## Returns the global position the body can climb to by going up at most
## `max_height` and then `ahead` metres along `dir`, landing on a floor.
## With `need_floor` false (climbing with jump) it may go over a thin wall
## and drop down the other side. Returns `body.global_position` unchanged
## when there is no such ledge.
static func find_climb(body: CharacterBody3D, dir: Vector3, max_height: float,
		need_floor: bool = true, ahead: float = 0.4, step: float = 0.05) -> Vector3:
	var start: Transform3D = body.global_transform
	dir = Vector3(dir.x, 0.0, dir.z).normalized()
	if dir == Vector3.ZERO or not body.test_move(start, dir * 0.1):
		return start.origin  # nothing in the way
	var h: float = step
	while h <= max_height + 0.001:
		if body.test_move(start, Vector3.UP * h):
			return start.origin  # ceiling or overhang
		var raised: Transform3D = start.translated(Vector3.UP * h)
		if not body.test_move(raised, dir * ahead):
			var over: Transform3D = raised.translated(dir * ahead)
			if not need_floor or body.test_move(over, Vector3.DOWN * (h + 0.1)):
				return over.origin  # there is a floor to land on
		h += step
	return start.origin


## Seconds a climb of `height` metres takes, given the time for a full mantle.
static func climb_duration(height: float, max_height: float, full_time: float) -> float:
	return maxf(0.06, full_time * clampf(height / maxf(max_height, 0.01), 0.0, 1.0))
