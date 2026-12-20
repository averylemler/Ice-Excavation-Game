class_name WorkerRoute
## Turns the nodes a WorkerPaths search found into the points a bear walks
## and the ladders it climbs: runs of walked nodes are pulled straight
## wherever the ground between is easy (WorkerPaths.clear), each ladder is
## a straight up or down at its foot. Pure functions, no nodes.
## Must NOT change game state.


## The path {"found": true, "points", "climbs"} (WorkerPaths) along `nodes`
## from `from` to `to` (world). `how` says how each node was reached
## (WorkerPaths.WALKED, NEW_LADDER or a standing ladder's index).
static func build(paths: WorkerPaths, from: Vector3, to: Vector3, nodes: Array[Vector3i],
		how: Dictionary[Vector3i, int], ladders: Array[Dictionary]) -> Dictionary:
	var kept: Array[Vector3i] = _straighten(paths, nodes, how)
	var points: PackedVector3Array = PackedVector3Array([from])
	var climbs: Array[Dictionary] = []
	for i: int in range(1, kept.size()):
		var a: Vector3i = kept[i - 1]
		var b: Vector3i = kept[i]
		var by: int = how[b]
		if by != WorkerPaths.WALKED:
			_climb(paths, a, b, by, ladders, points, climbs)
		if i < kept.size() - 1:
			points.append(paths.node_point(b))
	var end: PackedFloat32Array = paths.floors.floors_at(to, to.y)
	if WorkerFloors.nearest(end, to.y, paths.floors.max_step()) >= 0:
		points.append(to)
	else:
		points.append(paths.node_point(kept[kept.size() - 1]))
	return {"found": true, "points": points, "climbs": climbs}


# Adds the climb from `a` to `b` (a new ladder, or standing ladder `by`).
static func _climb(paths: WorkerPaths, a: Vector3i, b: Vector3i, by: int, ladders: Array[Dictionary],
		points: PackedVector3Array, climbs: Array[Dictionary]) -> void:
	var ya: float = paths.node_y(a)
	var yb: float = paths.node_y(b)
	var low_y: float = minf(ya, yb)
	var high_y: float = maxf(ya, yb)
	var foot: Vector3
	var yaw: float
	var height: float
	var fresh: bool = by == WorkerPaths.NEW_LADDER
	if fresh:
		foot = paths.new_foot(b)
		var low: Vector3i = a if ya < yb else b
		var high: Vector3i = b if ya < yb else a
		var dir: Vector2 = Vector2(high.x - low.x, high.y - low.y).normalized()
		yaw = atan2(-dir.x, -dir.y)
		height = high_y - low_y + paths.top_extra()
		fresh = not paths.has_ladder(foot, low_y, high_y, ladders)
	else:
		foot = ladders[by]["pos"]
		yaw = ladders[by]["yaw"]
		height = ladders[by]["height"]
	points.append(Vector3(foot.x, ya, foot.z))
	climbs.append({"foot": Vector3(foot.x, low_y, foot.z), "yaw": yaw, "height": height,
		"point": points.size() - 1, "new": fresh})
	points.append(Vector3(foot.x, yb, foot.z))


# Drops walked nodes a bear can walk straight past; nodes at either end of
# a climb are always kept.
static func _straighten(paths: WorkerPaths, nodes: Array[Vector3i], how: Dictionary[Vector3i, int]) -> Array[Vector3i]:
	if nodes.size() <= 2:
		return nodes
	var out: Array[Vector3i] = [nodes[0]]
	var i: int = 0
	while i < nodes.size() - 1:
		var j: int = i + 1
		if how[nodes[j]] == WorkerPaths.WALKED:
			while j + 1 < nodes.size() and how[nodes[j + 1]] == WorkerPaths.WALKED and paths.clear(nodes[i], nodes[j + 1]):
				j += 1
		out.append(nodes[j])
		i = j
	return out
