class_name WorkerFloors
extends RefCounted
## Where a bear can stand (Avery: "All bears can only walk through areas that
## are open air. They cannot walk through the ice or the ground"). The pit
## and the yard are columns path_cell wide. Each column has a list of floors
## from the top down: a floor is the top of ice (or the camp deck, the
## boardwalk, a walk surface such as a bridge) with at least path_headroom of
## open air above it, up to its ceiling (INF under the open sky). So a bear
## can stand at the bottom of a bore, on a landing, on a tunnel floor under
## an ice roof, but never inside the ice. Read from the ice data by stepping
## down each column path_scan_step at a time, only as deep as a search needs;
## cached and dropped where the ice changes. Owned by WorkerPaths (host).
## Must NOT change game state.

## Floors deeper than this many metres below the lowest point a search asks
## for are not read.
const SCAN_MARGIN: float = 2.0

var _config: WorkerConfig = null
var _terrain: PitTerrain = null
var _pit: PitConfig = null
# Per column: [floor y, ceiling y, ...] (world, top down), and how deep it was read (world y).
var _floors: Dictionary[Vector2i, PackedFloat32Array] = {}
var _read_to: Dictionary[Vector2i, float] = {}
var _surfaces: Array[AABB] = []


## The bears' numbers, the pit's ice and layout. Called by WorkerPaths.
func setup(config: WorkerConfig, terrain: PitTerrain, pit: PitConfig) -> void:
	_config = config
	_terrain = terrain
	_pit = pit
	terrain.ice_changed.connect(_on_ice_changed)


## Extra floors bears may walk on (world boxes; the top face is the floor),
## e.g. a bridge another system built. Replaces the last list.
func set_walk_surfaces(boxes: Array[AABB]) -> void:
	_surfaces = boxes.duplicate()
	forget_all()


## Every cached column is read again (walk surfaces changed, tests).
func forget_all() -> void:
	_floors.clear()
	_read_to.clear()


## Biggest step up or down a bear walks (m).
func max_step() -> float:
	return _config.path_max_step


## Columns read so far (debug overlay).
func cached_count() -> int:
	return _floors.size()


## The column a world point is in.
func cell_of(point: Vector3) -> Vector2i:
	return Vector2i(floori(point.x / _config.path_cell), floori(point.z / _config.path_cell))


## Centre of column `cell` (world x, z).
func centre(cell: Vector2i) -> Vector2:
	return (Vector2(cell) + Vector2(0.5, 0.5)) * _config.path_cell


## Column `cell`'s floors, [floor y, ceiling y, ...] (world, top down), read
## at least as deep as world y `down_to`.
func floors(cell: Vector2i, down_to: float) -> PackedFloat32Array:
	if _floors.has(cell) and _read_to[cell] <= down_to:
		return _floors[cell]
	var list: PackedFloat32Array = _read(centre(cell), down_to - SCAN_MARGIN)
	_floors[cell] = list
	_read_to[cell] = down_to - SCAN_MARGIN
	return list


## The floors at exact world (x, z), not cached (ladder feet, end points).
func floors_at(point: Vector3, down_to: float) -> PackedFloat32Array:
	return _read(Vector2(point.x, point.z), down_to - SCAN_MARGIN)


## Index (0 = the top floor) of the floor in `list` nearest world height
## `y`, if it is within `reach`. -1 if none.
static func nearest(list: PackedFloat32Array, y: float, reach: float) -> int:
	var best: int = -1
	var best_d: float = reach
	for k: int in list.size() / 2:
		var d: float = absf(list[k * 2] - y)
		if d <= best_d:
			best = k
			best_d = d
	return best


## True if the ice is solid at world `point`.
func solid(point: Vector3) -> bool:
	return _terrain.sample(_terrain.to_local(point)) < 0.0


## True if a vertical line at world (x, z) of `point` is open air from
## `point`.y up to `top_y` (a ladder fits there).
func open_between(point: Vector3, top_y: float) -> bool:
	var step: float = _config.path_scan_step
	var y: float = point.y + step
	while y < top_y:
		if solid(Vector3(point.x, y, point.z)):
			return false
		y += step
	return true


# Reads the floors at world (x, z) = `flat` down to world y `bottom`.
func _read(flat: Vector2, bottom: float) -> PackedFloat32Array:
	var world: Vector3 = Vector3(flat.x, 0.0, flat.y)
	var local: Vector3 = _terrain.to_local(world)
	var lift: float = _terrain.to_global(Vector3.ZERO).y  # pit space -> world height
	var spot: Vector2 = Vector2(local.x, local.z)
	var out: PackedFloat32Array = PackedFloat32Array()
	var extra: float = _surface_top(flat)
	if extra != -INF:
		out.append_array([extra, INF])
	if on_deck(_pit, _terrain, world, _config.boardwalk_half_width, _config.boardwalk_past_rim):
		out.append_array([_terrain.surface_y() + _pit.deck_height + lift, INF])
		return _top_down(out)
	if spot.x <= 0.0 or spot.y <= 0.0 or spot.x >= _pit.size_xz.x or spot.y >= _pit.size_xz.y \
			or PitOutline.distance(_pit, spot.x, spot.y) > 0.0:  # the snow outside the rim
		out.append_array([_terrain.surface_y() + lift, INF])
		return _top_down(out)
	_scan(out, spot, bottom - lift, lift)
	return _top_down(out)


# Steps down the pit column at `spot` from above the mounds to pit y
# `bottom`, adding [floor, ceiling] (world) wherever air with enough
# headroom meets ice below it.
func _scan(out: PackedFloat32Array, spot: Vector2, bottom: float, lift: float) -> void:
	var y: float = _terrain.surface_y() + _config.path_scan_above
	var ceiling: float = INF  # bottom of the ice above the air we are in
	var was_air: bool = true
	while y > maxf(bottom, 0.0):
		# Through air in small steps (no thin floor is missed); through ice
		# in steps a little under the headroom: a smaller gap is no room.
		var step: float = _config.path_scan_step if was_air else _config.path_headroom * 0.75
		var air: bool = _terrain.sample(Vector3(spot.x, y - step, spot.y)) >= 0.0
		if was_air and not air:
			var floor_y: float = _refine(spot, y - step, y)
			if ceiling - floor_y >= _config.path_headroom:
				out.append_array([floor_y + lift, ceiling + lift])
		elif not was_air and air:
			ceiling = _refine(spot, y - step, y)
		was_air = air
		y -= step


# Where between pit y `lo` and `hi` (one solid, one air) the ice surface is.
func _refine(spot: Vector2, lo: float, hi: float) -> float:
	var lo_solid: bool = _terrain.sample(Vector3(spot.x, lo, spot.y)) < 0.0
	for i: int in 4:
		var mid: float = (lo + hi) * 0.5
		if (_terrain.sample(Vector3(spot.x, mid, spot.y)) < 0.0) == lo_solid:
			lo = mid
		else:
			hi = mid
	return (lo + hi) * 0.5


# `list`'s [floor, ceiling] pairs sorted highest floor first.
static func _top_down(list: PackedFloat32Array) -> PackedFloat32Array:
	var pairs: Array[Vector2] = []
	for k: int in list.size() / 2:
		pairs.append(Vector2(list[k * 2], list[k * 2 + 1]))
	pairs.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.x > b.x)
	var out: PackedFloat32Array = PackedFloat32Array()
	for pair: Vector2 in pairs:
		out.append_array([pair.x, pair.y])
	return out


# Top of the highest walk surface over world (x, z), or -INF.
func _surface_top(flat: Vector2) -> float:
	var best: float = -INF
	for box: AABB in _surfaces:
		if flat.x >= box.position.x and flat.x <= box.end.x and flat.y >= box.position.z and flat.y <= box.end.z:
			best = maxf(best, box.end.y)
	return best


# The ice changed in `area` (pit local): its columns are read again.
func _on_ice_changed(area: AABB) -> void:
	if _floors.is_empty():
		return
	if area.size.x > 40.0 or area.size.z > 40.0:
		forget_all()
		return
	var a: Vector2i = cell_of(_terrain.to_global(area.position))
	var b: Vector2i = cell_of(_terrain.to_global(area.end))
	for x: int in range(mini(a.x, b.x), maxi(a.x, b.x) + 1):
		for z: int in range(mini(a.y, b.y), maxi(a.y, b.y) + 1):
			_floors.erase(Vector2i(x, z))
			_read_to.erase(Vector2i(x, z))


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
