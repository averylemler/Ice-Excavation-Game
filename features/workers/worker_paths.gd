class_name WorkerPaths
extends RefCounted
## Pathfinding for worker bears (Avery: "add pathfinding for the worker
## bears"). The pit and the yard around it are a grid of path_cell metre
## cells; each cell's ground is the camp deck or the boardwalk, else the first
## ice below the sky (so bores and dug holes are holes). A* walks between
## cells a bear can step between (path_max_step); a bigger drop or climb is a
## ladder, which costs more unless a ladder already stands there, so bears
## walk around bores and holes when that isn't much longer. The route is then
## pulled straight wherever the ground between two points is easy. A path is
## {"points": PackedVector3Array (world, `from` to `to`), "climbs":
## Array[Dictionary] {"foot": Vector3, "yaw": float, "height": float,
## "point": int (index of the climb's top or bottom point the bear reaches
## first), "new": bool (no ladder there yet)}}. Ground heights are cached and
## dropped where the ice changes. Owned by WorkerService (host). Must NOT
## change game state.

const NEIGHBOURS: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1),
	Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1)]

var _config: WorkerConfig = null
var _terrain: PitTerrain = null
var _pit: PitConfig = null
var _ladder_offset: float = 0.45
var _heights: Dictionary[Vector2i, float] = {}


## The bears' numbers, the pit's ice and layout. Called by WorkerService.
func setup(config: WorkerConfig, terrain: PitTerrain, pit: PitConfig) -> void:
	_config = config
	_terrain = terrain
	_pit = pit
	terrain.ice_changed.connect(_forget)
	if GameSession.machines != null:
		_ladder_offset = GameSession.machines.config.ladder_offset


## A path from `from` to `to` (world). `ladders` are the standing ladders
## ({"pos", "yaw", "height"}, MachineService). A straight line if no path
## is found within path_max_cells.
func find(from: Vector3, to: Vector3, ladders: Array[Dictionary]) -> Dictionary:
	var start: Vector2i = _cell_of(from)
	var goal: Vector2i = _cell_of(to)
	var ends: Dictionary[Vector2i, float] = {start: from.y, goal: to.y}
	var came: Dictionary[Vector2i, Vector2i] = {}
	var cost: Dictionary[Vector2i, float] = {start: 0.0}
	var closed: Dictionary[Vector2i, bool] = {}
	var heap: Array[Array] = []  # [f, cell], a binary min-heap on f
	_push(heap, _flat(start, goal), start)
	while not heap.is_empty() and closed.size() < _config.path_max_cells:
		var at: Vector2i = _pop(heap)
		if closed.has(at):
			continue
		closed[at] = true
		if at == goal:
			return _build(from, to, _straighten(_walk_back(came, goal), ends), ends, ladders)
		var h: float = _height(at, ends)
		for step: Vector2i in NEIGHBOURS:
			var next: Vector2i = at + step
			if closed.has(next):
				continue
			var nh: float = _height(next, ends)
			var rise: float = absf(nh - h)
			var add: float = Vector2(step).length() * _config.path_cell + rise
			if rise > _config.path_max_step:
				if step.x != 0 and step.y != 0:
					continue  # ladders only straight across
				add += rise * (_config.walk_speed / _config.climb_speed) + (0.0 if _has_ladder(at, next, h, nh, ladders) else _config.path_ladder_cost)
			var total: float = cost[at] + add
			if total < cost.get(next, INF):
				cost[next] = total
				came[next] = at
				_push(heap, total + _flat(next, goal), next)
	return {"points": PackedVector3Array([from, to]), "climbs": []}


## Ground height (world) a bear stands on at `point`'s x, z. Every PC.
func ground_y(point: Vector3) -> float:
	return _height(_cell_of(point), {})


func _push(heap: Array[Array], f: float, cell: Vector2i) -> void:
	heap.append([f, cell])
	var i: int = heap.size() - 1
	while i > 0:
		var parent: int = (i - 1) / 2
		if (heap[parent][0] as float) <= f:
			break
		var swap: Array = heap[parent]
		heap[parent] = heap[i]
		heap[i] = swap
		i = parent


func _pop(heap: Array[Array]) -> Vector2i:
	var top: Vector2i = heap[0][1]
	var last: Array = heap.pop_back()
	if heap.is_empty():
		return top
	heap[0] = last
	var i: int = 0
	while true:
		var small: int = i
		for child: int in [i * 2 + 1, i * 2 + 2]:
			if child < heap.size() and (heap[child][0] as float) < (heap[small][0] as float):
				small = child
		if small == i:
			break
		var swap: Array = heap[small]
		heap[small] = heap[i]
		heap[i] = swap
		i = small
	return top


# Every cell on the way from the start to `goal`.
func _walk_back(came: Dictionary[Vector2i, Vector2i], goal: Vector2i) -> Array[Vector2i]:
	var cells: Array[Vector2i] = [goal]
	while came.has(cells[0]):
		cells.push_front(came[cells[0]])
	return cells


# Drops cells a bear can walk straight past: from each kept cell, the
# furthest cell along the path that a straight walk reaches over easy ground
# (no step over path_max_step, never more than path_max_step off the straight
# line). Ladder edges are always kept.
func _straighten(cells: Array[Vector2i], ends: Dictionary[Vector2i, float]) -> Array[Vector2i]:
	if cells.size() <= 2:
		return cells
	var out: Array[Vector2i] = [cells[0]]
	var i: int = 0
	while i < cells.size() - 1:
		var j: int = i + 1
		while j + 1 < cells.size() and _easy(cells[j], cells[j + 1], ends) and _clear(cells[i], cells[j + 1], ends):
			j += 1
		out.append(cells[j])
		i = j
	return out


# True if the step between neighbouring cells `a` and `b` is walked.
func _easy(a: Vector2i, b: Vector2i, ends: Dictionary[Vector2i, float]) -> bool:
	return absf(_height(a, ends) - _height(b, ends)) <= _config.path_max_step


# True if a straight walk from `a` to `b` stays on easy ground.
func _clear(a: Vector2i, b: Vector2i, ends: Dictionary[Vector2i, float]) -> bool:
	var ha: float = _height(a, ends)
	var hb: float = _height(b, ends)
	var steps: int = maxi(1, ceili(_flat(a, b) / (_config.path_cell * 0.5)))
	var last: float = ha
	for k: int in range(1, steps + 1):
		var t: float = float(k) / steps
		var at: Vector2 = Vector2(a).lerp(Vector2(b), t)
		var h: float = _height(Vector2i(roundi(at.x), roundi(at.y)), ends)
		if absf(h - last) > _config.path_max_step or absf(h - lerpf(ha, hb, t)) > _config.path_max_step:
			return false
		last = h
	return true


# The points (cell centres on the ground, with a straight up-and-down at each
# ladder) and the climbs along `cells`.
func _build(from: Vector3, to: Vector3, cells: Array[Vector2i], ends: Dictionary[Vector2i, float],
		ladders: Array[Dictionary]) -> Dictionary:
	var points: PackedVector3Array = PackedVector3Array([from])
	var climbs: Array[Dictionary] = []
	for i: int in range(1, cells.size()):
		var a: Vector2i = cells[i - 1]
		var b: Vector2i = cells[i]
		var ha: float = _height(a, ends)
		var hb: float = _height(b, ends)
		if absf(hb - ha) > _config.path_max_step:
			var low: Vector2i = a if ha < hb else b
			var high: Vector2i = b if ha < hb else a
			var dir: Vector2 = Vector2(high - low).normalized()
			var edge: Vector2 = (_centre(low) + _centre(high)) * 0.5
			var foot: Vector2 = edge - dir * (_ladder_offset + _config.ladder_wall_gap)
			var low_y: float = minf(ha, hb)
			var high_y: float = maxf(ha, hb)
			points.append(Vector3(foot.x, ha, foot.y))
			climbs.append({"foot": Vector3(foot.x, low_y, foot.y), "yaw": atan2(-dir.x, -dir.y),
				"height": high_y - low_y + _top_extra(), "point": points.size() - 1,
				"new": not _has_ladder(a, b, ha, hb, ladders)})
			points.append(Vector3(foot.x, hb, foot.y))
		if i < cells.size() - 1:
			var c: Vector2 = _centre(b)
			points.append(Vector3(c.x, hb, c.y))
	points.append(to)
	return {"points": points, "climbs": climbs}


# True if a ladder stands between cells `a` and `b` (heights ha, hb).
func _has_ladder(a: Vector2i, b: Vector2i, ha: float, hb: float, ladders: Array[Dictionary]) -> bool:
	var edge: Vector2 = (_centre(a) + _centre(b)) * 0.5
	for ladder: Dictionary in ladders:
		var foot: Vector3 = ladder["pos"]
		var height: float = ladder["height"]
		if Vector2(foot.x, foot.z).distance_to(edge) < _config.path_cell * 1.2 \
				and foot.y <= minf(ha, hb) + _config.ladder_redo_depth and foot.y + height >= maxf(ha, hb):
			return true
	return false


func _top_extra() -> float:
	return GameSession.machines.config.ladder_top_extra if GameSession.machines != null else 1.0


# Ground height (world) of `cell`; `ends` overrides the start and goal.
func _height(cell: Vector2i, ends: Dictionary[Vector2i, float]) -> float:
	if ends.has(cell):
		return ends[cell]
	if _heights.has(cell):
		return _heights[cell]
	var world: Vector2 = _centre(cell)
	var local: Vector3 = _terrain.to_local(Vector3(world.x, 0.0, world.y))
	var spot: Vector2 = Vector2(local.x, local.z)
	var y: float = _terrain.surface_y()
	if on_deck(_pit, _terrain, Vector3(world.x, 0.0, world.y), _config.boardwalk_half_width, _config.boardwalk_past_rim):
		y += _pit.deck_height
	elif spot.x > 0.0 and spot.y > 0.0 and spot.x < _pit.size_xz.x and spot.y < _pit.size_xz.y:
		y = RobotBore.start_y(_terrain, spot)
	var h: float = _terrain.to_global(Vector3(spot.x, y, spot.y)).y
	_heights[cell] = h
	return h


## True if `world` (x, z) is on the camp deck or the boardwalk from it toward
## the museum (the camp centre is the world origin). Belts may run there too.
static func on_deck(pit: PitConfig, terrain: PitTerrain, world: Vector3, half_width: float, past_rim: float) -> bool:
	var local: Vector3 = terrain.to_local(world)
	if pit.camp_rect().has_point(Vector2(local.x, local.z)):
		return true
	var flat: Vector2 = Vector2(world.x, world.z)
	var dir: Vector2 = Vector2.from_angle(deg_to_rad(pit.walkway_degrees))
	var along: float = flat.dot(dir)
	return along > 0.0 and absf(flat.cross(dir)) < half_width and along < pit.outline_radius + past_rim


func _cell_of(point: Vector3) -> Vector2i:
	return Vector2i(floori(point.x / _config.path_cell), floori(point.z / _config.path_cell))


func _centre(cell: Vector2i) -> Vector2:
	return (Vector2(cell) + Vector2(0.5, 0.5)) * _config.path_cell


func _flat(a: Vector2i, b: Vector2i) -> float:
	return Vector2(a - b).length() * _config.path_cell


# The ice changed in `area` (pit local): its cells' ground must be found again.
func _forget(area: AABB) -> void:
	if _heights.size() == 0:
		return
	if area.size.x > 40.0 or area.size.z > 40.0:
		_heights.clear()
		return
	var lo: Vector3 = _terrain.to_global(area.position)
	var hi: Vector3 = _terrain.to_global(area.end)
	var a: Vector2i = _cell_of(lo)
	var b: Vector2i = _cell_of(hi)
	for x: int in range(a.x, b.x + 1):
		for z: int in range(a.y, b.y + 1):
			_heights.erase(Vector2i(x, z))
