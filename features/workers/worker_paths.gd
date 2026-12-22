class_name WorkerPaths
extends RefCounted
## Pathfinding for worker bears (Avery: "add pathfinding for the worker
## bears"; "All bears can only walk through areas that are open air"). A*
## over the floors of WorkerFloors: each column of the grid can have several
## (the top of the ice, a landing, a tunnel floor), and a bear only stands on
## a floor with headroom. It walks to a floor of a neighbouring column at
## most path_max_step up or down with headroom over both; a bigger climb is a
## ladder, only where the lower column is open air all the way up past the
## higher floor and the ladder's own line is clear of ice. A new ladder
## costs path_ladder_cost; ladders already standing (WorkerStairs', a
## hauler's) are walked as they are. The route is then pulled straight over
## easy ground. Only columns within path_margin of the box around both ends
## are searched. A path is {"found": bool, "points": PackedVector3Array
## (world, `from` to `to`; empty if there is no way), "climbs":
## Array[Dictionary] {"foot": Vector3, "yaw": float, "height": float,
## "point": int (index of the climb's first point), "new": bool}}. With no
## way through open air there is no path: bears never walk through ice.
## Owned by WorkerService (host). Must NOT change game state.

const NEIGHBOURS: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1),
	Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1)]
const NONE: Vector3i = Vector3i(0, 0, -1)
## How a node was reached: walking, a new ladder, or (>= 0) standing ladder n.
const WALKED: int = -1
const NEW_LADDER: int = -2

## Where bears can stand (columns of floors).
var floors: WorkerFloors = WorkerFloors.new()

## The path of the last finished search.
var result: Dictionary = {}

var _config: WorkerConfig = null
var _ladder_offset: float = 0.45
var _top_extra: float = 1.0
var _down_to: float = 0.0  # per search: how deep columns are read (world y)
var _feet: Dictionary[Vector3i, Vector3] = {}  # per search: new ladder foot by its top node
var _links: Dictionary[Vector3i, Array] = {}  # per search: node -> [[node, ladder index], ...]
var _box: Rect2 = Rect2()  # per search: columns outside it (world x, z) are not searched
# The rest of a search's state, so it can be spread over many frames.
var _seen: Dictionary[Vector2i, PackedFloat32Array] = {}  # columns as first read: digging meanwhile can't mix them up
var _came: Dictionary[Vector3i, Vector3i] = {}
var _how: Dictionary[Vector3i, int] = {}
var _cost: Dictionary[Vector3i, float] = {}
var _closed: Dictionary[Vector3i, bool] = {}
var _heap: WorkerHeap = WorkerHeap.new()
var _goal: Vector3i = NONE
var _from: Vector3 = Vector3.ZERO
var _to: Vector3 = Vector3.ZERO
var _ladders: Array[Dictionary] = []


## The bears' numbers, the pit's ice and layout. Called by WorkerService.
func setup(config: WorkerConfig, terrain: PitTerrain, pit: PitConfig) -> void:
	_config = config
	floors.setup(config, terrain, pit)
	if GameSession.machines != null:
		_ladder_offset = GameSession.machines.config.ladder_offset
		_top_extra = GameSession.machines.config.ladder_top_extra


## Extra floors bears may walk on, such as a bridge (world boxes, the top
## face is the floor). Call again with the new list whenever they change.
func set_walk_surfaces(boxes: Array[AABB]) -> void:
	floors.set_walk_surfaces(boxes)


## A path from `from` to `to` (world) through open air, searched in one go
## (0.1 s or more for a long one: during play use WorkerPathQueue).
## `ladders` are the standing ladders ({"pos", "yaw", "height"},
## MachineService). "found" is false (and "points" empty) if there is no way
## within path_max_cells.
func find(from: Vector3, to: Vector3, ladders: Array[Dictionary]) -> Dictionary:
	begin(from, to, ladders)
	advance(INF)
	return result


## A pathfinder for one search of its own, sharing this one's map of floors.
func fork() -> WorkerPaths:
	var other: WorkerPaths = WorkerPaths.new()
	other.floors = floors
	other._config = _config
	other._ladder_offset = _ladder_offset
	other._top_extra = _top_extra
	return other


## Starts a search (see find()); then call advance() until it is done.
func begin(from: Vector3, to: Vector3, ladders: Array[Dictionary]) -> void:
	_down_to = minf(from.y, to.y)
	_feet.clear()
	_seen.clear()
	_came.clear()
	_cost.clear()
	_closed.clear()
	_heap = WorkerHeap.new()
	_from = from
	_to = to
	_ladders = ladders
	result = _no_path()
	var start: Vector3i = _node_at(from)
	_goal = _node_at(to)
	_how = {start: WALKED}
	if start == NONE or _goal == NONE:
		return
	_links = _ladder_links(ladders)
	var margin: float = _config.path_margin
	_box = Rect2(Vector2(minf(from.x, to.x), minf(from.z, to.z)), Vector2(absf(from.x - to.x), absf(from.z - to.z))).grow(margin)
	_cost[start] = 0.0
	_heap.push(_flat(start, _goal), start)


## Searches on for about `budget_ms`. True when done; the path is in `result`.
func advance(budget_ms: float) -> bool:
	var t0: int = Time.get_ticks_usec()
	while not _heap.is_empty() and _closed.size() < _config.path_max_cells:
		if (Time.get_ticks_usec() - t0) / 1000.0 >= budget_ms:
			return false
		var at: Vector3i = _heap.pop()
		if _closed.has(at):
			continue
		_closed[at] = true
		if at == _goal:
			result = WorkerRoute.build(self, _from, _to, _walk_back(_came, _goal), _how, _ladders)
			return true
		for edge: Array in _edges(at, _ladders):
			var next: Vector3i = edge[0]
			var total: float = _cost[at] + (edge[1] as float)
			if not _closed.has(next) and total < _cost.get(next, INF):
				_cost[next] = total
				_came[next] = at
				_how[next] = edge[2]
				_push_foot(next, edge)
				_heap.push(total + _flat(next, _goal), next)
	return true


## A one-way walk (WorkerHaul) along `path` (see find()), plus "blocked":
## true (and a one-point path) if there is no way through open air, "from"
## and "to" to look again later.
static func walk_along(path: Dictionary, from: Vector3, to: Vector3) -> Dictionary:
	var found: bool = path["found"]
	var points: PackedVector3Array = path["points"] if found else PackedVector3Array([from])
	return {"path": points, "climbs": path["climbs"], "placed": 0, "t": 0.0, "blocked": not found, "from": from, "to": to}


## World height of `node`'s floor.
func node_y(node: Vector3i) -> float:
	return _column(Vector2i(node.x, node.y))[node.z * 2]


## World point on `node`'s floor at its column's centre.
func node_point(node: Vector3i) -> Vector3:
	var c: Vector2 = floors.centre(Vector2i(node.x, node.y))
	return Vector3(c.x, node_y(node), c.y)


## Height a ladder reaches above the floor it climbs to (MachineConfig).
func top_extra() -> float:
	return _top_extra


## The foot (world) of the new ladder the path climbs to reach `node`.
func new_foot(node: Vector3i) -> Vector3:
	return _feet[node]


## True if a bear walks straight from `a` to `b` (nodes) over easy ground.
func clear(a: Vector3i, b: Vector3i) -> bool:
	var pa: Vector3 = node_point(a)
	var pb: Vector3 = node_point(b)
	var steps: int = maxi(1, ceili(Vector2(pa.x - pb.x, pa.z - pb.z).length() / (_config.path_cell * 0.5)))
	var last: float = pa.y
	for k: int in range(1, steps + 1):
		var t: float = float(k) / steps
		var p: Vector3 = pa.lerp(pb, t)
		var list: PackedFloat32Array = _column(floors.cell_of(p))
		var i: int = WorkerFloors.nearest(list, last, _config.path_max_step)
		if i < 0 or absf(list[i * 2] - p.y) > _config.path_max_step or list[i * 2 + 1] - list[i * 2] < _config.path_headroom:
			return false
		last = list[i * 2]
	return true


# Column `cell`'s floors as this search first read them.
func _column(cell: Vector2i) -> PackedFloat32Array:
	if not _seen.has(cell):
		_seen[cell] = floors.floors(cell, _down_to)
	return _seen[cell]


## Seconds-weighted metres of the edges out of `at`: [[node, cost, how, foot], ...].
func _edges(at: Vector3i, ladders: Array[Dictionary]) -> Array[Array]:
	var out: Array[Array] = []
	var here: PackedFloat32Array = _column(Vector2i(at.x, at.y))
	var y: float = here[at.z * 2]
	var ceiling: float = here[at.z * 2 + 1]
	for step: Vector2i in NEIGHBOURS:
		var cell: Vector2i = Vector2i(at.x, at.y) + step
		if not _box.has_point(floors.centre(cell)):
			continue
		var diagonal: bool = step.x != 0 and step.y != 0
		var list: PackedFloat32Array = _column(cell)
		for k: int in list.size() / 2:
			var ny: float = list[k * 2]
			var nc: float = list[k * 2 + 1]
			var rise: float = absf(ny - y)
			var next: Vector3i = Vector3i(cell.x, cell.y, k)
			if rise <= _config.path_max_step:
				if minf(ceiling, nc) - maxf(y, ny) < _config.path_headroom:
					continue
				if diagonal and not (_can_step(Vector2i(at.x + step.x, at.y), y) and _can_step(Vector2i(at.x, at.y + step.y), y)):
					continue
				out.append([next, Vector2(step).length() * _config.path_cell + rise, WALKED, Vector3.ZERO])
			elif not diagonal:
				var foot: Vector3 = _ladder_foot(at, y, ceiling, next, ny, nc)
				if foot == Vector3.INF:
					continue
				var standing: bool = has_ladder(foot, minf(y, ny), maxf(y, ny), ladders)
				out.append([next, _config.path_cell + rise * (_config.walk_speed / _config.climb_speed)
					+ (0.0 if standing else _config.path_ladder_cost), NEW_LADDER, foot])
	for link: Array in _links.get(at, []):
		var other: Vector3i = link[0]
		out.append([other, absf(node_y(other) - y) * (_config.walk_speed / _config.climb_speed) + _config.path_cell,
			link[1], Vector3.ZERO])
	return out


# True if column `cell` has a floor a bear at `y` can step onto.
func _can_step(cell: Vector2i, y: float) -> bool:
	return WorkerFloors.nearest(_column(cell), y, _config.path_max_step) >= 0


# Where a new ladder between `a` (floor y, ceiling) and `b` (floor ny, nc),
# neighbouring columns, stands (world foot, in the lower column against the
# higher one), or INF if it can't: the lower column must be open air past
# the higher floor, and the ladder's line clear of ice.
func _ladder_foot(a: Vector3i, y: float, ceiling: float, b: Vector3i, ny: float, nc: float) -> Vector3:
	var low: Vector3i = a if y < ny else b
	var high: Vector3i = b if y < ny else a
	var low_y: float = minf(y, ny)
	var high_y: float = maxf(y, ny)
	if (ceiling if y < ny else nc) < high_y + _config.path_headroom:
		return Vector3.INF
	var lc: Vector2 = floors.centre(Vector2i(low.x, low.y))
	var dir: Vector2 = Vector2(Vector2i(high.x, high.y) - Vector2i(low.x, low.y))
	var edge: Vector2 = lc + dir * _config.path_cell * 0.5
	for spot: Vector2 in [edge - dir * (_ladder_offset + _config.ladder_wall_gap), lc]:
		var foot: Vector3 = Vector3(spot.x, low_y, spot.y)
		if floors.open_between(foot, high_y + _config.path_headroom * 0.5):
			return foot
	return Vector3.INF


func _push_foot(next: Vector3i, edge: Array) -> void:
	if (edge[2] as int) == NEW_LADDER:
		_feet[next] = edge[3]


# Standing ladders as links between the floor at each foot and the floor it
# climbs to (beside its top, toward the wall it leans on).
func _ladder_links(ladders: Array[Dictionary]) -> Dictionary[Vector3i, Array]:
	var links: Dictionary[Vector3i, Array] = {}
	for i: int in ladders.size():
		var foot: Vector3 = ladders[i]["pos"]
		var yaw: float = ladders[i]["yaw"]
		var height: float = ladders[i]["height"]
		var top_y: float = foot.y + height - _top_extra
		if top_y < _down_to - WorkerFloors.SCAN_MARGIN:
			continue
		var dir: Vector3 = Vector3(-sin(yaw), 0.0, -cos(yaw))
		var bottom: Vector3i = _node_near(floors.cell_of(foot), foot.y)
		var top: Vector3i = _node_near(floors.cell_of(foot + dir * (_ladder_offset + _config.ladder_wall_gap + _config.path_cell * 0.5)), top_y)
		if bottom == NONE or top == NONE or bottom == top:
			continue
		var at_bottom: Array = links.get(bottom, [])
		at_bottom.append([top, i])
		links[bottom] = at_bottom
		var at_top: Array = links.get(top, [])
		at_top.append([bottom, i])
		links[top] = at_top
	return links


## True if a standing ladder near `foot` reaches from `low_y` to `high_y`.
func has_ladder(foot: Vector3, low_y: float, high_y: float, ladders: Array[Dictionary]) -> bool:
	for ladder: Dictionary in ladders:
		var at: Vector3 = ladder["pos"]
		var height: float = ladder["height"]
		if Vector2(at.x - foot.x, at.z - foot.z).length() < _config.path_cell * 1.2 \
				and at.y <= low_y + _config.ladder_redo_depth and at.y + height >= high_y:
			return true
	return false


# The node a bear at `point` stands on: the floor of its column at or just
# below it, else the nearest floor of a neighbouring column. NONE if none.
func _node_at(point: Vector3) -> Vector3i:
	var cell: Vector2i = floors.cell_of(point)
	var list: PackedFloat32Array = _column(cell)
	for k: int in list.size() / 2:
		if list[k * 2] <= point.y + _config.path_max_step:
			return Vector3i(cell.x, cell.y, k) if point.y - list[k * 2] <= _config.path_headroom else NONE
	for step: Vector2i in NEIGHBOURS:
		var near: Vector3i = _node_near(cell + step, point.y)
		if near != NONE:
			return near
	return NONE


# The floor of column `cell` within reach of world height `y`, or NONE.
func _node_near(cell: Vector2i, y: float) -> Vector3i:
	var k: int = WorkerFloors.nearest(_column(cell), y, _config.path_max_step + 0.3)
	return Vector3i(cell.x, cell.y, k) if k >= 0 else NONE


# Every node on the way from the start to `goal`.
func _walk_back(came: Dictionary[Vector3i, Vector3i], goal: Vector3i) -> Array[Vector3i]:
	var nodes: Array[Vector3i] = [goal]
	while came.has(nodes[0]):
		nodes.push_front(came[nodes[0]])
	return nodes


func _flat(a: Vector3i, b: Vector3i) -> float:
	return Vector2(a.x - b.x, a.y - b.y).length() * _config.path_cell


func _no_path() -> Dictionary:
	return {"found": false, "points": PackedVector3Array(), "climbs": []}
