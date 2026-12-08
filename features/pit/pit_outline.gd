class_name PitOutline
## The pit's rim seen from above: an irregular circle (Avery: "a circle or an
## irregular shaped circle", not a square). Ice only fills the inside; the
## outside is snowy ground and the rock wall (PitSurroundings).
## The pit widens as it goes down: at height y the rim is radius_at() times
## PitConfig.rim_scale(y) (a cone turned upside down, wobbles and all).
## The radius wobbles with three sine waves around the pit's centre. Fixed by
## the config (not the pit's seed), so saves and late joiners always agree.
## Pure math plus a per-config cache of the grid. Must NOT create nodes.

## Distances are scaled by this so they never overestimate (the wobble tilts
## the rim a little away from "straight out from the centre").
const DISTANCE_SCALE: float = 0.95
## Chunk states (see chunk_states()).
const INSIDE: int = 0
const EDGE: int = 1
const OUTSIDE: int = 2

static var _cache: Dictionary = {}


## Rim radius (m) in the direction `angle` (radians, atan2(z, x) from the centre).
static func radius_at(config: PitConfig, angle: float) -> float:
	var w: Vector3 = config.outline_wobble
	var wobble: float = w.x * sin(2.0 * angle + 1.3) + w.y * sin(3.0 * angle + 4.1) + w.z * sin(5.0 * angle + 2.2)
	return config.outline_radius * (1.0 - (w.x + w.y + w.z) + wobble)


## Smallest and largest rim radius.
static func radius_range(config: PitConfig) -> Vector2:
	var w: Vector3 = config.outline_wobble
	return Vector2(config.outline_radius * (1.0 - 2.0 * (w.x + w.y + w.z)), config.outline_radius)


## Approximate distance (m) from pit-space (x, z) to the rim: negative inside.
## scale = PitConfig.rim_scale(y) for the rim at height y (1 = the top).
static func distance(config: PitConfig, x: float, z: float, scale: float = 1.0) -> float:
	var d: Vector2 = Vector2(x, z) - centre(config)
	return (d.length() - radius_at(config, atan2(d.y, d.x)) * scale) * DISTANCE_SCALE


## True if the whole xz rectangle is inside the rim (at rim scale `scale`),
## at least `margin` m in.
static func encloses(config: PitConfig, rect: Rect2, margin: float, scale: float = 1.0) -> bool:
	for corner: Vector2 in [rect.position, rect.end, Vector2(rect.position.x, rect.end.y), Vector2(rect.end.x, rect.position.y)]:
		if distance(config, corner.x, corner.y, scale) > -margin:
			return false
	return true


## Area (m2) inside the rim at the top.
static func area(config: PitConfig) -> float:
	var sum: float = 0.0
	var steps: int = 360
	for i: int in steps:
		var r: float = radius_at(config, TAU * i / steps)
		sum += 0.5 * r * r * TAU / steps
	return sum


## Centre of the pit (pit space x, z).
static func centre(config: PitConfig) -> Vector2:
	return config.size_xz * 0.5


## Signed distance (m) to the rim, clamped to +-limit, from a grid column's
## distance to the centre `r`, its top rim radius `rim` and the row's rim scale.
static func value(r: float, rim: float, scale: float, limit: float) -> float:
	return clampf((r - rim * scale) * DISTANCE_SCALE, -limit, limit)


## Per grid column (x + points.x * z): {"r": distance to the centre, "rim":
## top rim radius in that direction}. Built once per config and grid, then
## shared (read-only). Columns far from every rim get a stand-in rim radius
## that gives the same clamped value() at every height.
static func columns(config: PitConfig, points: Vector3i, cell: float, limit: float) -> Dictionary:
	return _entry(config, points, cell, limit)


## Per chunk (cx + count.x * (cy + count.y * cz)): INSIDE (the rim never
## changes a value there), OUTSIDE (all air) or EDGE (the rim is near or
## crosses it). Conservative: some EDGE chunks are really all inside.
static func chunk_states(config: PitConfig, points: Vector3i, cell: float, limit: float,
		chunk_cells: int) -> PackedByteArray:
	var entry: Dictionary = _entry(config, points, cell, limit)
	if entry.has("chunks"):
		return entry["chunks"]
	var r_arr: PackedFloat32Array = entry["r"]
	var rim_arr: PackedFloat32Array = entry["rim"]
	var count: Vector3i = Vector3i((Vector3(points) / chunk_cells).ceil())
	var states: PackedByteArray = PackedByteArray()
	states.resize(count.x * count.y * count.z)
	for cz: int in count.z:
		for cx: int in count.x:
			var r_lo: float = INF
			var r_hi: float = -INF
			var rim_lo: float = INF
			var rim_hi: float = -INF
			for z: int in range(cz * chunk_cells, mini((cz + 1) * chunk_cells + 1, points.z)):
				for x: int in range(cx * chunk_cells, mini((cx + 1) * chunk_cells + 1, points.x)):
					var i: int = x + points.x * z
					r_lo = minf(r_lo, r_arr[i])
					r_hi = maxf(r_hi, r_arr[i])
					rim_lo = minf(rim_lo, rim_arr[i])
					rim_hi = maxf(rim_hi, rim_arr[i])
			for cy: int in count.y:
				# Higher rows have the narrower rim (smaller scale).
				var s_top: float = config.rim_scale(mini((cy + 1) * chunk_cells, points.y - 1) * cell)
				var s_bottom: float = config.rim_scale(cy * chunk_cells * cell)
				var state: int = EDGE
				if value(r_hi, rim_lo, s_top, limit) <= -limit:
					state = INSIDE
				elif value(r_lo, rim_hi, s_bottom, limit) >= limit:
					state = OUTSIDE
				states[cx + count.x * (cy + count.y * cz)] = state
	entry["chunks"] = states
	return states


static func _entry(config: PitConfig, points: Vector3i, cell: float, limit: float) -> Dictionary:
	var key: String = "%d|%s|%f|%f|%f|%f|%f" % [config.get_instance_id(), points, cell, limit, config.outline_radius,
			config.outline_widen, config.depth()]
	if _cache.has(key):
		return _cache[key]
	var n: int = points.x * points.z
	var r_arr: PackedFloat32Array = PackedFloat32Array()
	r_arr.resize(n)
	var rim_arr: PackedFloat32Array = PackedFloat32Array()
	rim_arr.resize(n)
	var c: Vector2 = centre(config)
	var span: Vector2 = radius_range(config)
	var widest: float = 1.0 + maxf(config.outline_widen, 0.0)
	# Closer in than near_in every row is ice; farther out than near_out every
	# row is air: the exact rim radius doesn't matter there.
	var near_in: float = span.x - limit * 2.0
	var near_out: float = span.y * widest + limit * 2.0
	for z: int in points.z:
		var dz: float = z * cell - c.y
		for x: int in points.x:
			var dx: float = x * cell - c.x
			var r: float = sqrt(dx * dx + dz * dz)
			var i: int = x + points.x * z
			r_arr[i] = r
			if r < near_in:
				rim_arr[i] = span.x
			elif r > near_out:
				rim_arr[i] = span.y
			else:
				rim_arr[i] = radius_at(config, atan2(dz, dx))
	var entry: Dictionary = {"r": r_arr, "rim": rim_arr}
	_cache[key] = entry
	return entry
