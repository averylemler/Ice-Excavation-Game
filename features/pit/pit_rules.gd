class_name PitRules
extends RefCounted
## What each spot in the pit is made of, as fast lookups for carving:
## which layer a height is in, what that ice is worth, and whether a tool may
## cut a grid point (rock skin at the round rim and the grid's sides, the camp
## posts, and layers too hard for the tool, except close to a find). Also the
## untouched pit's value at any grid point (original()): ice from the floor
## gap up to the surface, inside the rim that widens as it goes down.
## Built from PitConfig. Pure data + math. Must NOT change ice.

var layer_bottoms: PackedFloat32Array = PackedFloat32Array()
var layer_tiers: PackedInt32Array = PackedInt32Array()
var layer_values: PackedFloat32Array = PackedFloat32Array()
var layer_shades: PackedFloat32Array = PackedFloat32Array()
var surface_y: float = 0.0
## Pit-space boxes around finds; ice inside them can be cut by any tool.
var soft_boxes: Array[AABB] = []
## Pit-space boxes around finds that an Ice Robot (CarveOp.ROBOT_TIER) never cuts.
var shell_boxes: Array[AABB] = []
## Raised mounds on the surface (PitMounds), for the frost look of cut ice.
var mounds: Array[AABB] = []
## Per grid column: distance to the pit's centre and top rim radius
## (PitOutline.columns). Shared, read-only.
var rim_r: PackedFloat32Array = PackedFloat32Array()
var rim_radius: PackedFloat32Array = PackedFloat32Array()
## Per grid row: rim scale (PitConfig.rim_scale) and the flat value (above
## the surface or below the floor = air), clamped.
var row_scale: PackedFloat32Array = PackedFloat32Array()
var row_base: PackedFloat32Array = PackedFloat32Array()

var _posts: PackedVector2Array = PackedVector2Array()
var _post_r2: float = 0.0
var _last_point: Vector3i = Vector3i.ZERO
var _row: int = 0
var _skin: float = 0.0
var _cell: float = 0.06
var _limit: float = 0.18


## Reads the layers, posts, rim and grid size from the config. limit = the
## volume's clamp (PitVolume.clamp_limit()).
func setup(config: PitConfig, grid_points: Vector3i, limit: float) -> void:
	surface_y = config.depth()
	_limit = limit
	layer_bottoms.clear()
	layer_tiers.clear()
	layer_values.clear()
	layer_shades.clear()
	for i: int in config.layers.size():
		var layer: PitLayer = config.layers[i]
		layer_bottoms.append(config.layer_top(i) - layer.thickness)
		layer_tiers.append(layer.min_tool_tier)
		layer_values.append(layer.value_multiplier)
		layer_shades.append(layer.shade)
	_posts = config.post_positions()
	_post_r2 = config.post_radius * config.post_radius
	_last_point = grid_points - Vector3i.ONE
	_row = grid_points.x
	_cell = config.cell_size
	_skin = -1.5 * config.cell_size  # about one grid point of ice stays at the rim
	soft_boxes.clear()
	shell_boxes.clear()
	mounds.clear()
	var rim: Dictionary = PitOutline.columns(config, grid_points, config.cell_size, limit)
	rim_r = rim["r"]
	rim_radius = rim["rim"]
	row_scale.resize(grid_points.y)
	row_base.resize(grid_points.y)
	var floor_y: float = config.floor_y()
	for y: int in grid_points.y:
		var h: float = y * _cell
		row_scale[y] = config.rim_scale(h)
		row_base[y] = clampf(maxf(h - surface_y, floor_y - h), -limit, limit)


## Distance to the rim at grid point (x, y, z), clamped (negative = inside).
func outline_at(x: int, y: int, z: int) -> float:
	var i: int = x + _row * z
	return PitOutline.value(rim_r[i], rim_radius[i], row_scale[y], _limit)


## The untouched pit's value at a grid point (before any digging).
func original(x: int, y: int, z: int) -> float:
	return maxf(row_base[y], outline_at(x, y, z))


## Index of the layer at pit-space height y (0 = top).
func layer_index_at(y: float) -> int:
	for i: int in layer_bottoms.size():
		if y >= layer_bottoms[i]:
			return i
	return layer_bottoms.size() - 1


## Price multiplier of ice at height y.
func value_at(y: float) -> float:
	return layer_values[layer_index_at(y)]


## True if no grid point in lo..hi (grid coords; pit-space plo..phi) can be
## protected for this tier, so carving may skip the per-point check.
func box_is_free(lo: Vector3i, hi: Vector3i, plo: Vector3, phi: Vector3, tier: int) -> bool:
	if lo.x <= 0 or lo.z <= 0 or lo.y <= 0 or hi.x >= _last_point.x or hi.z >= _last_point.z:
		return false
	if not rim_r.is_empty():
		var mid: Vector2i = (Vector2i(lo.x, lo.z) + Vector2i(hi.x, hi.z)) / 2
		var half_diag: float = Vector2(hi.x - lo.x, hi.z - lo.z).length() * 0.5 * _cell
		# The rim is narrowest at the box's top row.
		if outline_at(mid.x, mini(hi.y, row_scale.size() - 1), mid.y) + half_diag * 1.1 > _skin:
			return false  # the box may reach the rock skin at the rim
	var post_r: float = sqrt(_post_r2)
	for post: Vector2 in _posts:
		if post.x + post_r > plo.x and post.x - post_r < phi.x and post.y + post_r > plo.z and post.y - post_r < phi.z:
			return false
	if tier == CarveOp.ROBOT_TIER:
		var box: AABB = AABB(plo, phi - plo)
		for shell: AABB in shell_boxes:
			if shell.intersects(box):
				return false
	if tier >= CarveOp.ANY_TIER:
		return true
	for i: int in range(layer_index_at(minf(phi.y, surface_y)), layer_index_at(plo.y) + 1):
		if layer_tiers[i] > tier:
			return false
	return true


## True if grid point g (at pit-space p) must not be cut by a tool of this tier.
func is_protected(g: Vector3i, p: Vector3, tier: int) -> bool:
	if g.x == 0 or g.z == 0 or g.y == 0 or g.x == _last_point.x or g.z == _last_point.z:
		return true  # rock skin: the grid's sides (row 0 is air under the ice anyway)
	if not rim_r.is_empty() and outline_at(g.x, g.y, g.z) > _skin:
		return true  # rock skin along the round rim
	for post: Vector2 in _posts:
		if (p.x - post.x) * (p.x - post.x) + (p.z - post.y) * (p.z - post.y) < _post_r2:
			return true
	if tier == CarveOp.ROBOT_TIER:
		for shell: AABB in shell_boxes:
			if shell.has_point(p):
				return true
		return false
	if tier >= CarveOp.ANY_TIER or p.y >= surface_y:
		return false
	if layer_tiers[layer_index_at(p.y)] <= tier:
		return false
	for box: AABB in soft_boxes:
		if box.has_point(p):
			return false
	return true
