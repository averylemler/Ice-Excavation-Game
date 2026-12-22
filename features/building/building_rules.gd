class_name BuildingRules
## Pure math for building around camp, the same on every PC: where a hole
## cover rests, and where a bridge starts and ends. The host checks requests
## with these; the placer uses them for its hints.
## Must NOT touch the scene tree or game state.


## Pit-space heights of the ice under the edges of a cover of `size` m centred
## on pit-space (x, z) and turned by `yaw`, looking down from `top`.
static func edge_heights(terrain: PitTerrain, x: float, z: float, top: float, size: float, yaw: float = 0.0) -> Array[float]:
	var half: float = size * 0.5
	var edges: Array[float] = []
	for offset: Vector2 in [Vector2(-half, -half), Vector2(half, -half), Vector2(-half, half), Vector2(half, half),
			Vector2(0.0, -half), Vector2(0.0, half), Vector2(-half, 0.0), Vector2(half, 0.0)]:
		var at: Vector2 = offset.rotated(-yaw)
		edges.append(terrain.floor_height(x + at.x, z + at.y, top))
	return edges


## Pit-space height that cover would rest at: the highest ice under its
## edges. NAN if there is no hole there (the middle is less than `min_drop`
## lower than the edges) or the edges have nothing to rest on.
static func cover_height(terrain: PitTerrain, x: float, z: float, top: float, size: float, min_drop: float, yaw: float = 0.0) -> float:
	var edges: Array[float] = edge_heights(terrain, x, z, top, size, yaw)
	var rest: float = edges.max()
	var resting: int = 0
	for h: float in edges:
		resting += 1 if h >= rest - 0.35 else 0
	if rest < 0.0 or resting < 2:
		return NAN
	var middle: float = terrain.floor_height(x, z, rest - 0.05)
	return rest if rest - middle >= min_drop else NAN


## Where a bridge from the camp deck goes when built facing `dir` (world xz,
## any length) from `from` (world xz, on the deck). The camp centre is the
## world origin. Returns {"start": Vector2 (world xz on the deck's edge),
## "length": float} or {} if `from` is not on the deck or the rim is too far.
static func bridge_span(pit: PitConfig, from: Vector2, dir: Vector2, overlap: float, max_length: float) -> Dictionary:
	var half: Vector2 = pit.camp_size * 0.5
	if absf(from.x) > half.x + 0.6 or absf(from.y) > half.y + 0.6 or dir.length() < 0.01:
		return {}
	var d: Vector2 = dir.normalized()
	var t: float = INF
	if absf(d.x) > 0.001:
		t = minf(t, ((half.x if d.x > 0.0 else -half.x) - from.x) / d.x)
	if absf(d.y) > 0.001:
		t = minf(t, ((half.y if d.y > 0.0 else -half.y) - from.y) / d.y)
	var start: Vector2 = from + d * maxf(t, 0.0)
	var length: float = 0.0
	while length < max_length:
		var p: Vector2 = start + d * length + pit.camp_center
		if PitOutline.distance(pit, p.x, p.y) > 0.0:
			return {"start": start, "length": length + overlap}
		length += 0.25
	return {}


## The walkable top of a bridge as small world boxes, one per metre (for the
## bears' walk grid; small boxes so a slanted bridge doesn't cover a wide square).
static func bridge_boxes(start: Vector3, yaw: float, length: float, width: float) -> Array[AABB]:
	var d: Vector3 = Vector3(sin(yaw), 0.0, cos(yaw))
	var side: Vector3 = Vector3(d.z, 0.0, -d.x) * width * 0.5
	var out: Array[AABB] = []
	var t: float = 0.0
	while t < length:
		var a: Vector3 = start + d * t
		var b: Vector3 = start + d * minf(t + 1.0, length)
		var box: AABB = AABB(a - side, Vector3.ZERO).expand(a + side).expand(b - side).expand(b + side)
		box.position.y -= 0.1
		box.size.y = 0.1
		out.append(box)
		t += 1.0
	return out
