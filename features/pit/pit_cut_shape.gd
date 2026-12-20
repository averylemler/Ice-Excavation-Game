class_name PitCutShape
extends RefCounted
## One shape being cut out of the pit (a tool chip or a find's hollow) and the
## loop that cuts it. Points are visited in small blocks first so the slow
## per-point distance (noise for chips) runs only where the surface really is:
## - a block entirely outside the shape is skipped,
## - a block entirely deep inside a chip is set to air without any noise.
## Used only by PitVolume. Pure math, no nodes.

## Points per block side for the quick checks.
const BLOCK: int = 4

## Signed distance (pit space) to the shape: negative = inside.
var distance: Callable
var center: Vector3 = Vector3.ZERO
## For chips: the distance from the centre inside which every point is cut,
## and beyond which none is. Negative = not a chip (use the 1-Lipschitz rule).
var inner_radius: float = -1.0
var outer_radius: float = -1.0
## Half size of the box around `center` that holds the whole shape.
var half_extent: Vector3 = Vector3.ZERO
## Chips only: how far the chip's edges are rounded into dug ice next to it
## (metres, see CarveBrush.blend_max). Points more than `limit` outside the
## chip are still skipped: a blend there could only touch ice deep below the
## surface, which never shows.
var blend: float = 0.0
## When > 0, cut() notes in near_surface the region index of every changed
## point that ends up this close to the surface (for IceVolume.smooth_bumps).
var smooth_band: float = 0.0
var near_surface: PackedInt32Array = PackedInt32Array()

# Keeps a chip's brush alive (a Callable alone does not hold a RefCounted).
var _brush: CarveBrush = null


## A tool chip: a noisy sphere between radius*(1-roughness) and radius*(1+roughness)
## (for beam tools: that far from the beam's centre line).
## Its edges are rounded over p_blend metres (smooth digging).
static func for_chip(op: CarveOp, p_blend: float = 0.0) -> PitCutShape:
	var brush: CarveBrush = CarveBrush.new()
	brush.setup(op)
	var shape: PitCutShape = PitCutShape.new()
	shape._brush = brush
	shape.distance = brush.distance
	shape.center = op.center
	shape.inner_radius = op.radius * (1.0 - op.roughness)
	shape.outer_radius = brush.side_reach()
	shape.half_extent = brush.half_extent()
	shape.blend = p_blend
	return shape


## Any true distance function (changes at most 1 m per metre), e.g. a find,
## reaching at most `reach` from its centre.
static func for_distance(p_center: Vector3, p_distance: Callable, reach: float) -> PitCutShape:
	var shape: PitCutShape = PitCutShape.new()
	shape.distance = p_distance
	shape.center = p_center
	shape.half_extent = Vector3.ONE * reach
	return shape


## Any true distance function held inside `box` (a saw groove).
static func for_box(box: AABB, p_distance: Callable) -> PitCutShape:
	var shape: PitCutShape = PitCutShape.new()
	shape.distance = p_distance
	shape.center = box.get_center()
	shape.half_extent = box.size * 0.5
	return shape


## Cuts the shape out of region points b_lo..b_hi (grid coords; region starts
## at grid `origin`). Values are clamped to +-limit. Returns the occupancy
## removed and counts protected points in result.blocked_points.
func cut(region: PitRegion, origin: Vector3i, b_lo: Vector3i, b_hi: Vector3i, cell_size: float,
		limit: float, rules: PitRules, tier: int, result: IceCarveResult) -> float:
	var half_diagonal: float = (BLOCK - 1) * cell_size * 0.5 * sqrt(3.0)
	var removed: float = 0.0
	for bz: int in range(b_lo.z, b_hi.z + 1, BLOCK):
		for by: int in range(b_lo.y, b_hi.y + 1, BLOCK):
			for bx: int in range(b_lo.x, b_hi.x + 1, BLOCK):
				var lo: Vector3i = Vector3i(bx, by, bz)
				var hi: Vector3i = (lo + Vector3i.ONE * (BLOCK - 1)).min(b_hi)
				var mid: Vector3 = (Vector3(lo) + Vector3(hi)) * 0.5 * cell_size
				var solid: bool = false
				if inner_radius < 0.0:
					if distance.call(mid) - half_diagonal >= limit:
						continue  # every point too far outside to change
				else:
					var from_center: float = _brush.axis_distance(mid)
					if from_center - half_diagonal - outer_radius >= limit:
						continue
					solid = from_center + half_diagonal - inner_radius <= -limit  # all cut to air
				var free: bool = rules.box_is_free(lo, hi, Vector3(lo) * cell_size, Vector3(hi) * cell_size, tier)
				removed += _cut_block(region, origin, lo, hi, cell_size, limit, solid,
						null if free else rules, tier, result)
	return removed


# rules = null: nothing in this block is protected (skip the per-point check).
func _cut_block(region: PitRegion, origin: Vector3i, lo: Vector3i, hi: Vector3i, cell_size: float,
		limit: float, solid: bool, rules: PitRules, tier: int, result: IceCarveResult) -> float:
	var dim: Vector3i = region.points
	var removed: float = 0.0
	for z: int in range(lo.z, hi.z + 1):
		for y: int in range(lo.y, hi.y + 1):
			for x: int in range(lo.x, hi.x + 1):
				var idx: int = (x - origin.x) + dim.x * ((y - origin.y) + dim.y * (z - origin.z))
				var old: float = region.values[idx]
				if old >= limit:
					continue
				var p: Vector3 = Vector3(x, y, z) * cell_size
				var cut_to: float = limit
				if not solid:
					# Blending only matters next to dug ice; deep solid ice gets the plain cut.
					var k: float = blend if old > -limit else 0.0
					if inner_radius >= 0.0 and outer_radius - _brush.axis_distance(p) <= old - k:
						continue  # too far outside the chip to change (skips the noise)
					cut_to = -(distance.call(p) as float)
					if k > 0.0:
						cut_to = CarveBrush.blend_max(old, cut_to, k)
				if cut_to <= old:
					continue
				if rules != null and rules.is_protected(Vector3i(x, y, z), p, tier):
					result.blocked_points += 1
					continue
				var new_value: float = minf(cut_to, limit)
				region.values[idx] = new_value
				removed += _occupancy(old, cell_size) - _occupancy(new_value, cell_size)
				if new_value < smooth_band and new_value > -smooth_band and region.is_inner_point(idx):
					near_surface.append(idx)
	return removed


## Adds ice to `region` (whose first point is grid point `lo`): every point
## inside the shape (signed distance, negative = inside) becomes ice, for the
## mounds when a pit is made. Points are clamped to +-limit.
static func fill(region: PitRegion, lo: Vector3i, hi: Vector3i, cell_size: float, limit: float,
		shape_distance: Callable) -> void:
	var dim: Vector3i = region.points
	# 4x4x4 blocks first (the mound shape is only roughly a distance, so the
	# margin is doubled): far outside = unchanged, deep inside = solid ice.
	var margin: float = 2.0 * 3.0 * cell_size * 0.5 * sqrt(3.0)
	for bz: int in range(lo.z, hi.z + 1, 4):
		for by: int in range(lo.y, hi.y + 1, 4):
			for bx: int in range(lo.x, hi.x + 1, 4):
				var b_hi: Vector3i = Vector3i(bx + 3, by + 3, bz + 3).min(hi)
				var mid: Vector3 = (Vector3(bx, by, bz) + Vector3(b_hi)) * 0.5 * cell_size
				var d_mid: float = shape_distance.call(mid)
				if d_mid - margin >= limit:
					continue
				var solid: bool = d_mid + margin <= -limit
				for z: int in range(bz, b_hi.z + 1):
					for y: int in range(by, b_hi.y + 1):
						for x: int in range(bx, b_hi.x + 1):
							var i: int = (x - lo.x) + dim.x * ((y - lo.y) + dim.y * (z - lo.z))
							if region.values[i] <= -limit:
								continue
							var raw: float = -limit if solid else shape_distance.call(Vector3(x, y, z) * cell_size)
							region.values[i] = minf(region.values[i], clampf(raw, -limit, limit))


static func _occupancy(v: float, cell_size: float) -> float:
	return clampf(0.5 - v / cell_size, 0.0, 1.0)
