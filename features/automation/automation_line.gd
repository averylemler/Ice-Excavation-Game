class_name AutomationLine
## Math for the conveyor line: which belts join up into one line from the
## Hopper to the Block Compactor, and the path ice rides along. Belts are
## {"a": Vector3, "b": Vector3} in world space; ice rides from a to b (a belt
## laid the other way round still joins). Pure functions, no nodes.
## Must NOT change game state.

## A belt end this close (m, across) to the hopper's or the compactor's centre
## plugs into it.
const HOPPER_REACH: float = 1.6
const COMPACTOR_REACH: float = 1.4
## A belt end this close (m) to the bear shop's counter hands it the ice.
const STORE_REACH: float = 1.8


## Follows the belts from the hopper at `hopper` (world) to the compactor at
## `compactor` (world). `tolerance` = how close two belt ends must be to join.
## Returns {"points": PackedVector3Array (hopper, belt ends..., compactor if
## connected), "belts": Array[int] in order, "connected": bool, "length": float}.
static func trace(hopper: Vector3, belts: Array[Dictionary], compactor: Vector3, has_compactor: bool,
		tolerance: float, end_reach: float = COMPACTOR_REACH) -> Dictionary:
	var points: PackedVector3Array = PackedVector3Array([hopper])
	var order: Array[int] = []
	var used: Dictionary[int, bool] = {}
	var at: Vector3 = hopper
	var reach: float = HOPPER_REACH
	var connected: bool = false
	while true:
		if has_compactor and not order.is_empty() and _flat(at, compactor) <= end_reach:
			connected = true
			break
		var best: int = -1
		var best_far: Vector3 = Vector3.ZERO
		var best_d: float = reach
		for i: int in belts.size():
			if used.has(i):
				continue
			var a: Vector3 = belts[i]["a"]
			var b: Vector3 = belts[i]["b"]
			if _flat(at, a) <= best_d:
				best = i
				best_d = _flat(at, a)
				best_far = b
			if _flat(at, b) < best_d:
				best = i
				best_d = _flat(at, b)
				best_far = a
		if best < 0:
			break
		used[best] = true
		order.append(best)
		points.append(best_far)
		at = best_far
		reach = tolerance
	if connected:
		points.append(compactor)
	var length: float = 0.0
	for i: int in range(1, points.size()):
		length += points[i - 1].distance_to(points[i])
	return {"points": points, "belts": order, "connected": connected, "length": length}


## Which way ice rides each belt, for drawing its arrows. `line` is a
## trace() result. Returns one {"from": Vector3, "to": Vector3, "live": bool}
## per belt, in the belts' order: a belt in the line from the hopper runs
## away from the hopper (even if it was laid the other way round) and is
## live; any other belt runs from where it was started (a) to where it was
## ended (b) and is not live.
static func flow(belts: Array[Dictionary], line: Dictionary) -> Array[Dictionary]:
	return flow_all(belts, [line])


## Like flow(), for several trace() results at once (the hopper's line and
## the compactor-to-shop block line): a belt in any of them runs the way its
## line carries ice and is live.
static func flow_all(belts: Array[Dictionary], lines: Array[Dictionary]) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for belt: Dictionary in belts:
		result.append({"from": belt["a"], "to": belt["b"], "live": false})
	for line: Dictionary in lines:
		_mark_line(result, belts, line)
	return result


static func _mark_line(result: Array[Dictionary], belts: Array[Dictionary], line: Dictionary) -> void:
	var order: Array = line.get("belts", [])
	var points: PackedVector3Array = line.get("points", PackedVector3Array())
	for k: int in order.size():
		var index: int = order[k]
		if index < 0 or index >= belts.size() or k + 1 >= points.size():
			continue
		var a: Vector3 = belts[index]["a"]
		var b: Vector3 = belts[index]["b"]
		var far: Vector3 = points[k + 1]
		var reversed: bool = far.is_equal_approx(a) and not far.is_equal_approx(b)
		result[index] = {"from": b if reversed else a, "to": a if reversed else b, "live": true}


## The conveyor lines for belts `belts` (Avery: a belt can run straight to
## the store): "line" from the hopper at `hopper` (INF: not placed) to the
## compactor, or else to the store at `store`, with "to_store"; and
## "blocks" from the compactor to the store. Every PC traces the same.
static func trace_all(hopper: Vector3, belts: Array[Dictionary], compactor: Vector3, has_compactor: bool,
		store: Vector3, tolerance: float) -> Dictionary:
	var none: Dictionary = {"points": PackedVector3Array(), "belts": [], "connected": false, "length": 0.0, "to_store": false}
	var line: Dictionary = none.duplicate(true)
	if hopper != Vector3.INF:
		line = trace(hopper, belts, compactor, has_compactor, tolerance)
		line["to_store"] = false
		if not line["connected"] and store != Vector3.INF:
			var to_store: Dictionary = trace(hopper, belts, store, true, tolerance, STORE_REACH)
			if to_store["connected"]:
				line = to_store
				line["to_store"] = true
	var blocks: Dictionary = none.duplicate(true)
	if has_compactor and store != Vector3.INF:
		blocks = trace(compactor, belts, store, true, tolerance, STORE_REACH)
		blocks["to_store"] = true
	return {"line": line, "blocks": blocks}


## The nearest belt end to `p` within `distance` (world), or `p` itself.
static func snap(p: Vector3, belts: Array[Dictionary], distance: float) -> Vector3:
	var best: Vector3 = p
	var best_d: float = distance
	for belt: Dictionary in belts:
		for key: String in ["a", "b"]:
			var end: Vector3 = belt[key]
			if _flat(p, end) < best_d:
				best_d = _flat(p, end)
				best = end
	return best


## The point `t` metres along a polyline (clamped to its ends).
static func point_along(points: PackedVector3Array, t: float) -> Vector3:
	if points.is_empty():
		return Vector3.ZERO
	var left: float = maxf(t, 0.0)
	for i: int in range(1, points.size()):
		var seg: float = points[i - 1].distance_to(points[i])
		if left <= seg and seg > 0.0:
			return points[i - 1].lerp(points[i], left / seg)
		left -= seg
	return points[points.size() - 1]


static func _flat(p: Vector3, q: Vector3) -> float:
	return Vector2(p.x - q.x, p.z - q.z).length()
