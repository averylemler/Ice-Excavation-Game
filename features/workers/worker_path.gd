class_name WorkerPath
extends RefCounted
## Finds a walking route for a worker bear over the top of the pit's ice
## (Avery: "add pathfinding for the worker bears"). The bears walk on the
## ice open to the sky (or the camp deck), so the ground is a height map:
## A* over a grid of WorkerConfig.path_cell squares, where a step up or down
## of more than path_max_step costs path_climb_penalty metres extra per
## metre. So a bear walks around other bores, deep holes, mounds and dug
## cliffs when going around is not much longer, and takes the smallest drop
## when there is no way around (the deck's edge). The route is then pulled
## straight wherever the ground between two points is easy. Only the host
## runs it (WorkerHaulers, once per trip); the route travels with the trip.
## Reads the ice; must NOT change game state.

const NEIGHBOURS: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1),
	Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1)]
## Coarse step (m) of the downward scan for the ice's top, then refined.
const SCAN_STEP: float = 0.3
## Metres above the flat surface where the scan starts (mounds stand on it).
const SCAN_ABOVE: float = 3.0

## Cells looked at by the last find() (debug, tests).
var cells_searched: int = 0

var _terrain: PitTerrain
var _pit: PitConfig
var _config: WorkerConfig
var _deck_y: float = 0.0
var _goal: Vector3 = Vector3.ZERO
var _goal_radius: float = 0.0
var _heights: Dictionary[Vector2i, float] = {}


func _init(terrain: PitTerrain, pit: PitConfig, config: WorkerConfig) -> void:
	_terrain = terrain
	_pit = pit
	_config = config


## Route from `start` to `goal` (world): its points, first = start, last =
## goal, each on the ground. Within `goal_radius` of the goal the ground is
## taken as the goal's height (the rim of the bore the bear climbs into).
## `deck_y` = world height of the camp deck. If the search gives up (too
## many cells), the straight line [start, goal].
func find(start: Vector3, goal: Vector3, goal_radius: float, deck_y: float) -> PackedVector3Array:
	_deck_y = deck_y
	_goal = goal
	_goal_radius = goal_radius
	_heights.clear()
	cells_searched = 0
	var from: Vector2i = _cell(start)
	var to: Vector2i = _cell(goal)
	var lo: Vector2i = from.min(to) - Vector2i.ONE * _margin_cells()
	var hi: Vector2i = from.max(to) + Vector2i.ONE * _margin_cells()
	var cells: PackedVector2Array = _search(from, to, Rect2i(lo, hi - lo + Vector2i.ONE))
	if cells.is_empty():
		return PackedVector3Array([start, goal])
	var points: PackedVector3Array = PackedVector3Array([start])
	for i: int in range(1, cells.size() - 1):
		var c: Vector2i = Vector2i(cells[i])
		points.append(_centre(c))
	points.append(goal)
	return _pull_straight(points)


## Length (m) of a route on the ground plane.
static func length(points: PackedVector3Array) -> float:
	var total: float = 0.0
	for i: int in range(1, points.size()):
		total += Vector2(points[i].x - points[i - 1].x, points[i].z - points[i - 1].z).length()
	return total


## The point `distance` metres along a route (on the ground plane; y from
## the route's points).
static func point_at(points: PackedVector3Array, distance: float) -> Vector3:
	if points.is_empty():
		return Vector3.ZERO
	var left: float = maxf(distance, 0.0)
	for i: int in range(1, points.size()):
		var a: Vector3 = points[i - 1]
		var b: Vector3 = points[i]
		var leg: float = Vector2(b.x - a.x, b.z - a.z).length()
		if left <= leg:
			return a.lerp(b, left / leg) if leg > 0.0 else b
		left -= leg
	return points[points.size() - 1]


## The next corner of a route after `distance` metres (what the bear faces).
static func corner_after(points: PackedVector3Array, distance: float) -> Vector3:
	var walked: float = 0.0
	for i: int in range(1, points.size()):
		walked += Vector2(points[i].x - points[i - 1].x, points[i].z - points[i - 1].z).length()
		if walked > distance + 0.01:
			return points[i]
	return points[points.size() - 1] if not points.is_empty() else Vector3.ZERO


# A* from `from` to `to` inside `area`. Cells as Vector2, or empty.
func _search(from: Vector2i, to: Vector2i, area: Rect2i) -> PackedVector2Array:
	var open: Array[Vector2i] = [from]  # small lists: a linear pick is fast enough
	var came: Dictionary[Vector2i, Vector2i] = {}
	var cost: Dictionary[Vector2i, float] = {from: 0.0}
	var guess: Dictionary[Vector2i, float] = {from: _distance(from, to)}
	var closed: Dictionary[Vector2i, bool] = {}
	while not open.is_empty():
		var best: int = 0
		for i: int in range(1, open.size()):
			if guess[open[i]] < guess[open[best]]:
				best = i
		var now: Vector2i = open[best]
		open.remove_at(best)
		if now == to:
			return _trace(came, now)
		closed[now] = true
		cells_searched += 1
		if cells_searched > _config.path_max_cells:
			return PackedVector2Array()
		var here: float = _height(now)
		for step: Vector2i in NEIGHBOURS:
			var next: Vector2i = now + step
			if closed.has(next) or not area.has_point(next):
				continue
			var climb: float = absf(_height(next) - here)
			var extra: float = maxf(climb - _config.path_max_step, 0.0) * _config.path_climb_penalty
			var through: float = cost[now] + Vector2(step).length() * _config.path_cell + extra
			if through < cost.get(next, INF):
				came[next] = now
				cost[next] = through
				guess[next] = through + _distance(next, to)
				if not open.has(next):
					open.append(next)
	return PackedVector2Array()


func _trace(came: Dictionary[Vector2i, Vector2i], last: Vector2i) -> PackedVector2Array:
	var out: PackedVector2Array = PackedVector2Array([Vector2(last)])
	var now: Vector2i = last
	while came.has(now):
		now = came[now]
		out.append(Vector2(now))
	out.reverse()
	return out


# Drops every corner the bear can skip: the ground on the straight line
# between the corners before and after it has no step it couldn't walk.
func _pull_straight(points: PackedVector3Array) -> PackedVector3Array:
	var out: PackedVector3Array = PackedVector3Array([points[0]])
	var anchor: int = 0
	var i: int = 1
	while i < points.size() - 1:
		if not _easy(points[anchor], points[i + 1]):
			out.append(points[i])
			anchor = i
		i += 1
	out.append(points[points.size() - 1])
	return out


# True if the ground from `a` to `b` has no step over path_max_step.
func _easy(a: Vector3, b: Vector3) -> bool:
	var span: float = Vector2(b.x - a.x, b.z - a.z).length()
	var steps: int = maxi(1, ceili(span / (_config.path_cell * 0.5)))
	var last: float = _height(_cell(a))
	for k: int in range(1, steps + 1):
		var h: float = _height(_cell(a.lerp(b, float(k) / steps)))
		if absf(h - last) > _config.path_max_step:
			return false
		last = h
	return true


func _margin_cells() -> int:
	return ceili(_config.path_margin / _config.path_cell)


func _distance(a: Vector2i, b: Vector2i) -> float:
	return Vector2(a - b).length() * _config.path_cell


func _cell(p: Vector3) -> Vector2i:
	return Vector2i(floori(p.x / _config.path_cell), floori(p.z / _config.path_cell))


func _centre(c: Vector2i) -> Vector3:
	var x: float = (c.x + 0.5) * _config.path_cell
	var z: float = (c.y + 0.5) * _config.path_cell
	return Vector3(x, _height(c), z)


# World height of the ground at cell `c` (remembered for this search).
func _height(c: Vector2i) -> float:
	if _heights.has(c):
		return _heights[c]
	var x: float = (c.x + 0.5) * _config.path_cell
	var z: float = (c.y + 0.5) * _config.path_cell
	var h: float
	if Vector2(x - _goal.x, z - _goal.z).length() <= _goal_radius:
		h = _goal.y
	else:
		h = _ground(Vector3(x, 0.0, z))
	_heights[c] = h
	return h


# World height of the top of the ice open to the sky (or the deck) at
# `point`'s x, z: a coarse scan down, refined between the last two samples.
func _ground(point: Vector3) -> float:
	var local: Vector3 = _terrain.to_local(point)
	var spot: Vector2 = Vector2(local.x, local.z)
	if _pit.camp_rect().has_point(spot):
		return _deck_y
	var y: float = _terrain.surface_y() + SCAN_ABOVE
	var found: float = -1.0
	while y > 0.0:
		if _terrain.sample(Vector3(spot.x, y, spot.y)) < 0.0:
			found = y
			break
		y -= SCAN_STEP
	if found < 0.0:
		found = _terrain.surface_y()  # outside the ice grid: the snow (as RobotBore.start_y)
	else:
		var air: float = found + SCAN_STEP
		for _i: int in 5:
			var mid: float = (found + air) * 0.5
			if _terrain.sample(Vector3(spot.x, mid, spot.y)) < 0.0:
				found = mid
			else:
				air = mid
	return _terrain.to_global(Vector3(spot.x, found, spot.y)).y
