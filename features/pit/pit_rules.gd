class_name PitRules
extends RefCounted
## What each spot in the pit is made of, as fast lookups for carving:
## which layer a height is in, what that ice is worth, and whether a tool may
## cut a grid point (rock skin at the walls and floor, the camp posts, and
## layers too hard for the tool, except close to a find).
## Built from PitConfig. Pure data + math. Must NOT change ice.

var layer_bottoms: PackedFloat32Array = PackedFloat32Array()
var layer_tiers: PackedInt32Array = PackedInt32Array()
var layer_values: PackedFloat32Array = PackedFloat32Array()
var layer_shades: PackedFloat32Array = PackedFloat32Array()
var surface_y: float = 0.0
## Pit-space boxes around finds; ice inside them can be cut by any tool.
var soft_boxes: Array[AABB] = []
## Raised mounds on the surface (PitMounds), for the frost look of cut ice.
var mounds: Array[AABB] = []

var _posts: PackedVector2Array = PackedVector2Array()
var _post_r2: float = 0.0
var _last_point: Vector3i = Vector3i.ZERO


## Reads the layers, posts and grid size from the config.
func setup(config: PitConfig, grid_points: Vector3i) -> void:
	surface_y = config.depth()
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
	soft_boxes.clear()
	mounds.clear()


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
	var post_r: float = sqrt(_post_r2)
	for post: Vector2 in _posts:
		if post.x + post_r > plo.x and post.x - post_r < phi.x and post.y + post_r > plo.z and post.y - post_r < phi.z:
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
		return true  # rock skin: walls and bedrock floor
	for post: Vector2 in _posts:
		if (p.x - post.x) * (p.x - post.x) + (p.z - post.y) * (p.z - post.y) < _post_r2:
			return true
	if tier >= CarveOp.ANY_TIER or p.y >= surface_y:
		return false
	if layer_tiers[layer_index_at(p.y)] <= tier:
		return false
	for box: AABB in soft_boxes:
		if box.has_point(p):
			return false
	return true
