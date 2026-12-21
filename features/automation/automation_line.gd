class_name AutomationLine
## Math for conveyor lines: which belts join up into a line from a machine
## that sends ice (a Hopper, or a Block Compactor sending blocks) to one that
## takes it (a Block Compactor, a Trading Chute or the bear shop), and the
## path the ice rides. There can be many lines (Avery: several conveyor
## systems). Belts are {"a": Vector3, "b": Vector3} in world space; a belt
## laid either way round joins. Pure functions, no nodes.
## Must NOT change game state.

## A belt end this close (m, across) to a machine's centre plugs into it.
const HOPPER_REACH: float = 1.6
const COMPACTOR_REACH: float = 1.4
const CHUTE_REACH: float = 1.4
## A belt end this close (m) to the bear shop's counter hands it the ice.
const STORE_REACH: float = 1.8

## An empty line (nothing connected).
const NONE: Dictionary = {"points": [], "belts": [], "connected": false, "length": 0.0, "source": "", "sink": ""}


## Follows the belts from a machine at `start` (its centre, world) until a
## belt end reaches one of `sinks` (each {"key": String, "pos": Vector3,
## "reach": float}). `tolerance` = how close two belt ends must be to join.
## Belts whose index is in `taken` are skipped (they belong to another
## line). Returns {"points": PackedVector3Array (start, belt ends..., sink
## centre if connected), "belts": Array[int] in riding order, "connected",
## "length", "sink": the sink's key or ""}.
static func trace_from(start: Vector3, start_reach: float, belts: Array[Dictionary], sinks: Array[Dictionary],
		tolerance: float, taken: Dictionary = {}) -> Dictionary:
	var points: PackedVector3Array = PackedVector3Array([start])
	var order: Array[int] = []
	var used: Dictionary = taken.duplicate()
	var at: Vector3 = start
	var reach: float = start_reach
	var sink: Dictionary = {}
	while true:
		if not order.is_empty():
			sink = _sink_at(at, sinks)
			if not sink.is_empty():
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
	var connected: bool = not sink.is_empty()
	if connected:
		points.append(sink["pos"] as Vector3)
	var length: float = 0.0
	for i: int in range(1, points.size()):
		length += points[i - 1].distance_to(points[i])
	var key: String = sink.get("key", "")
	return {"points": points, "belts": order, "connected": connected, "length": length, "sink": key}


## Every line the belts make. `sources` are the machines that send ice, in
## the order they claim belts: each {"key": String, "pos": Vector3, "reach":
## float, "sinks": Array[Dictionary] (see trace_from)}. A connected line
## claims its belts, so no belt carries two lines. Returns one trace_from()
## result per source (with "source" = its key), connected or not.
static func trace_network(sources: Array[Dictionary], belts: Array[Dictionary], tolerance: float) -> Array[Dictionary]:
	var taken: Dictionary = {}
	var lines: Array[Dictionary] = []
	for source: Dictionary in sources:
		var sinks: Array[Dictionary] = []
		var given: Array = source["sinks"]
		sinks.assign(given)
		var start: Vector3 = source["pos"]
		var reach: float = source["reach"]
		var line: Dictionary = trace_from(start, reach, belts, sinks, tolerance, taken)
		line["source"] = source["key"]
		if line["connected"]:
			for index: int in line["belts"]:
				taken[index] = true
		lines.append(line)
	return lines


## Which way ice rides each belt, for drawing its arrows. A belt in a
## CONNECTED line runs the way that line carries ice (even if it was laid
## the other way round) and is live; any other belt runs from where it was
## started (a) to where it was ended (b) and is not live. Unconnected lines
## never turn a belt round (B-040: the compactor's half-traced block line
## flipped the hopper's belt to point back at the hopper). Returns one
## {"from", "to", "live"} per belt, in the belts' order.
static func flow_all(belts: Array[Dictionary], lines: Array[Dictionary]) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for belt: Dictionary in belts:
		result.append({"from": belt["a"], "to": belt["b"], "live": false})
	for line: Dictionary in lines:
		if line.get("connected", false):
			_mark_line(result, belts, line)
	return result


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


## Splits the run from `a` to `b` into belts no longer than `longest` m
## (the build flow lays one long click as several segments).
static func split(a: Vector3, b: Vector3, longest: float) -> Array[Dictionary]:
	var length: float = _flat(a, b)
	var parts: int = maxi(1, ceili(length / maxf(longest, 0.1) - 0.0001))
	var result: Array[Dictionary] = []
	for i: int in parts:
		result.append({"a": a.lerp(b, float(i) / parts), "b": a.lerp(b, float(i + 1) / parts)})
	return result


## Where a belt leaves or meets a machine at `centre` toward `toward`: the
## edge of a circle of `radius` m around it (world, at the centre's height).
static func port(centre: Vector3, toward: Vector3, radius: float) -> Vector3:
	var flat: Vector3 = Vector3(toward.x - centre.x, 0.0, toward.z - centre.z)
	if flat.length() < 0.01:
		return centre
	return centre + flat.normalized() * minf(radius, flat.length())


## Flat (x, z) distance between two points.
static func flat_distance(p: Vector3, q: Vector3) -> float:
	return _flat(p, q)


static func _sink_at(at: Vector3, sinks: Array[Dictionary]) -> Dictionary:
	var best: Dictionary = {}
	var best_d: float = INF
	for sink: Dictionary in sinks:
		var spot: Vector3 = sink["pos"]
		var d: float = _flat(at, spot)
		if d <= (sink["reach"] as float) and d < best_d:
			best = sink
			best_d = d
	return best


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


static func _flat(p: Vector3, q: Vector3) -> float:
	return Vector2(p.x - q.x, p.z - q.z).length()
