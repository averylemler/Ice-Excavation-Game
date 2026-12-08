class_name PitOutline
## The pit's rim seen from above: an irregular circle (Avery: "a circle or an
## irregular shaped circle", not a square). Ice only fills the inside; the
## outside is snowy ground and the rock wall (PitSurroundings).
## The radius wobbles with three sine waves around the pit's centre. Fixed by
## the config (not the pit's seed), so saves and late joiners always agree.
## Pure math plus a per-config cache of the grid. Must NOT create nodes.

## Distances are scaled by this so they never overestimate (the wobble tilts
## the rim a little away from "straight out from the centre").
const DISTANCE_SCALE: float = 0.95
## Column states (see column_states()).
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
static func distance(config: PitConfig, x: float, z: float) -> float:
	var d: Vector2 = Vector2(x, z) - centre(config)
	return (d.length() - radius_at(config, atan2(d.y, d.x))) * DISTANCE_SCALE


## True if the whole xz rectangle is inside the rim, at least `margin` m in.
static func encloses(config: PitConfig, rect: Rect2, margin: float) -> bool:
	for corner: Vector2 in [rect.position, rect.end, Vector2(rect.position.x, rect.end.y), Vector2(rect.end.x, rect.position.y)]:
		if distance(config, corner.x, corner.y) > -margin:
			return false
	return true


## Area (m2) inside the rim.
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


## Distance to the rim at every grid column (x + points.x * z), clamped to
## +-limit. Built once per config and grid, then shared (read-only).
static func grid(config: PitConfig, points: Vector3i, cell: float, limit: float) -> PackedFloat32Array:
	return _entry(config, points, cell, limit)["grid"]


## Per chunk column (cx + columns.x * cz): INSIDE (the rim never changes a
## value there), OUTSIDE (all air) or EDGE (the rim is near or crosses it).
static func column_states(config: PitConfig, points: Vector3i, cell: float, limit: float,
		chunk_cells: int) -> PackedByteArray:
	var entry: Dictionary = _entry(config, points, cell, limit)
	if not entry.has("columns"):
		var g: PackedFloat32Array = entry["grid"]
		var columns: Vector2i = Vector2i(ceili(float(points.x) / chunk_cells), ceili(float(points.z) / chunk_cells))
		var states: PackedByteArray = PackedByteArray()
		states.resize(columns.x * columns.y)
		for cz: int in columns.y:
			for cx: int in columns.x:
				var all_in: bool = true
				var all_out: bool = true
				for z: int in range(cz * chunk_cells, mini((cz + 1) * chunk_cells + 1, points.z)):
					for x: int in range(cx * chunk_cells, mini((cx + 1) * chunk_cells + 1, points.x)):
						var v: float = g[x + points.x * z]
						all_in = all_in and v <= -limit
						all_out = all_out and v >= limit
				states[cx + columns.x * cz] = INSIDE if all_in else (OUTSIDE if all_out else EDGE)
		entry["columns"] = states
	return entry["columns"]


static func _entry(config: PitConfig, points: Vector3i, cell: float, limit: float) -> Dictionary:
	var key: String = "%d|%s|%f|%f|%f" % [config.get_instance_id(), points, cell, limit, config.outline_radius]
	if _cache.has(key):
		return _cache[key]
	var g: PackedFloat32Array = PackedFloat32Array()
	g.resize(points.x * points.z)
	var c: Vector2 = centre(config)
	var span: Vector2 = radius_range(config)
	var near_in: float = span.x - limit * 2.0
	var near_out: float = span.y + limit * 2.0
	for z: int in points.z:
		var dz: float = z * cell - c.y
		for x: int in points.x:
			var dx: float = x * cell - c.x
			var r: float = sqrt(dx * dx + dz * dz)
			var v: float
			if r < near_in:
				v = -limit
			elif r > near_out:
				v = limit
			else:
				v = clampf((r - radius_at(config, atan2(dz, dx))) * DISTANCE_SCALE, -limit, limit)
			g[x + points.x * z] = v
	var entry: Dictionary = {"grid": g}
	_cache[key] = entry
	return entry
