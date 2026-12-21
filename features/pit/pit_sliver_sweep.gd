class_name PitSliverSweep
## After a saw cut has set its blocks free (PitBlockFinder.take): finds the
## thin scraps of ice left between this cut's grooves and older cuts or
## holes (Avery 2026-12-20: "it's leaving a spot of ice") and takes them out,
## so the floor of a sawn grid comes out clean. A scrap is ice that is at
## most `max_cells` grid points thick across the cut (along a direction
## square to the blade) with air on both sides, above the cut's bottom and
## right next to one of its grooves. Rock, camp posts, too-hard ice and the
## soft ice around finds are never taken. Used only by PitBlockFinder.
## Pure data, same result on every PC. Must NOT make blocks or touch packs.


## Removes the scraps from `region` (the finder's scratch copy, grid point
## `lo` first; `air` is the value of open air). Returns Vector2(litres,
## value litres) of what it took.
static func sweep(region: PitRegion, lo: Vector3i, slots: Array[SawSlot], into: Vector3, floor_depth: float,
		max_cells: int, rules: PitRules, free: bool, tier: int, soft: Array[AABB], air: float) -> Vector2:
	if max_cells <= 0:
		return Vector2.ZERO
	var cell: float = region.cell_size
	var dim: Vector3i = region.points
	var axes: Array[Vector3i] = _across_axes(into)
	var reach: float = cell * (max_cells + 1)
	var marked: PackedInt32Array = PackedInt32Array()
	for slot: SawSlot in slots:
		var b: AABB = slot.bounds().grow(reach)
		var s_lo: Vector3i = (Vector3i((b.position / cell).floor()) - lo).clamp(Vector3i.ONE, dim - Vector3i.ONE * 2)
		var s_hi: Vector3i = (Vector3i((b.end / cell).ceil()) - lo).clamp(Vector3i.ONE, dim - Vector3i.ONE * 2)
		for z: int in range(s_lo.z, s_hi.z + 1):
			for y: int in range(s_lo.y, s_hi.y + 1):
				for x: int in range(s_lo.x, s_hi.x + 1):
					var l: int = x + dim.x * (y + dim.y * z)
					if region.values[l] >= 0.0:
						continue
					var p: Vector3 = region.origin + Vector3(x, y, z) * cell
					if p.dot(into) > floor_depth or slot.distance(p) > reach:
						continue
					if _is_thin(region, Vector3i(x, y, z), axes, max_cells) \
							and not _kept(lo + Vector3i(x, y, z), p, rules, free, tier, soft):
						marked.append(l)
	var litres_per_point: float = cell * cell * cell * PitBlockFinder.LITRES_PER_CUBIC_METRE
	var taken: Vector2 = Vector2.ZERO
	for l: int in marked:
		var v: float = region.values[l]
		if v >= 0.0:
			continue  # marked twice (near two grooves)
		var litres: float = clampf(0.5 - v / cell, 0.0, 1.0) * litres_per_point
		var y_pos: float = region.origin.y + float((l / dim.x) % dim.y) * cell
		taken += Vector2(litres, litres * rules.value_at(y_pos))
		region.values[l] = air
	return taken


# The two grid axes most square to the blade (x and z for a cut into a floor).
static func _across_axes(into: Vector3) -> Array[Vector3i]:
	var axes: Array[int] = [0, 1, 2]
	var a: Vector3 = into.abs()
	axes.sort_custom(func(i: int, j: int) -> bool: return a[i] < a[j])
	var units: Array[Vector3i] = [Vector3i(1, 0, 0), Vector3i(0, 1, 0), Vector3i(0, 0, 1)]
	return [units[axes[0]], units[axes[1]]]


# True if the ice at grid point g is part of a run at most `max_cells` long
# along one of `axes`, with air (not the region's edge) at both ends.
static func _is_thin(region: PitRegion, g: Vector3i, axes: Array[Vector3i], max_cells: int) -> bool:
	var dim: Vector3i = region.points
	for axis: Vector3i in axes:
		var run: int = 1
		var closed: int = 0
		for dir: int in [-1, 1]:
			for k: int in range(1, max_cells + 2):
				var n: Vector3i = g + axis * (dir * k)
				if n.x < 0 or n.y < 0 or n.z < 0 or n.x >= dim.x or n.y >= dim.y or n.z >= dim.z:
					break
				if region.values[n.x + dim.x * (n.y + dim.y * n.z)] >= 0.0:
					closed += 1
					break
				run += 1
		if closed == 2 and run <= max_cells:
			return true
	return false


# True for ice the sweep must leave: rock, posts, too-hard ice, near a find.
static func _kept(g: Vector3i, p: Vector3, rules: PitRules, free: bool, tier: int, soft: Array[AABB]) -> bool:
	if not free and rules.is_protected(g, p, tier):
		return true
	for s: AABB in soft:
		if s.has_point(p):
			return true
	return false
