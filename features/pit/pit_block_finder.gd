class_name PitBlockFinder
## After a saw line was cut into the pit: finds the pieces of ice the cut set
## free and takes them out of the pit, so they can become ice blocks.
## A piece is free when, looking only at the ice between the surface and the
## bottom of the cut (the "slab"), it is walled in on every side by grooves
## or air. It then breaks off along the bottom of the cut, like a quarried
## block levered off its bed. Pieces that reach the edge of the search box,
## rock, a camp post, ice too hard for the saw, or the soft ice around a find
## stay in the pit. Only pieces touching this cut's grooves are looked at.
## Used only by PitTerrain.saw_line(). Pure data, same result on every PC.

const LITRES_PER_CUBIC_METRE: float = 1000.0


## Takes the freed pieces out of `volume`. slots: the cut's grooves (pit
## space); into / bottom: the blade direction and the depth of the cut's
## flat bottom (position.dot(into)); margin: how far (m) to the sides to
## look; pieces over max_litres stay; thin scraps up to sliver_cells thick
## left beside the grooves are swept away (PitSliverSweep). Returns
## {"pieces": Array[Dictionary] (IcePieces.copy_piece() data in pit space
## plus "value" and "shade"), "result": IceCarveResult (what changed, for
## remeshing), "slivers": Vector2(litres, value litres) swept away}.
static func take(volume: PitVolume, slots: Array[SawSlot], into: Vector3, bottom: float, margin: float,
		tier: int, max_litres: float, sliver_cells: int = 0) -> Dictionary:
	var cell: float = volume.cell_size
	var box: AABB = slots[0].bounds()
	for slot: SawSlot in slots:
		box = box.merge(slot.bounds())
	var side: Vector3 = (Vector3.ONE - into.abs()) * margin + Vector3.ONE * cell * 2.0
	box.position -= side
	box.size += side * 2.0
	var lo: Vector3i = Vector3i((box.position / cell).floor()).clamp(Vector3i.ZERO, volume.points - Vector3i.ONE)
	var hi: Vector3i = Vector3i((box.end / cell).ceil()).clamp(Vector3i.ZERO, volume.points - Vector3i.ONE)
	var region: PitRegion = volume.extract(lo, hi)
	var before: PackedFloat32Array = region.values.duplicate()
	var rules: PitRules = volume.rules
	var free: bool = rules.box_is_free(lo, hi, Vector3(lo) * cell, Vector3(hi) * cell, tier)
	var soft: Array[AABB] = []
	var area: AABB = AABB(Vector3(lo) * cell, Vector3(hi - lo) * cell)
	for s: AABB in rules.soft_boxes:
		if s.intersects(area):
			soft.append(s)
	var dim: Vector3i = region.points
	var sx: int = dim.x
	var sxy: int = dim.x * dim.y
	var floor_depth: float = bottom - cell * 0.5
	# state: 0 = not seen, 1 = in the piece being filled, 2 = stays, 3 = taken.
	var state: PackedByteArray = PackedByteArray()
	state.resize(sxy * dim.z)
	var pieces: Array[Dictionary] = []
	var litres_per_point: float = cell * cell * cell * LITRES_PER_CUBIC_METRE
	var stack: PackedInt32Array = PackedInt32Array()
	for start: int in _seeds(region, lo, slots, into, floor_depth):
		if state[start] != 0:
			continue
		var piece: PackedInt32Array = PackedInt32Array()
		var stays: bool = false
		var litres: float = 0.0
		state[start] = 1
		stack.append(start)
		while not stack.is_empty() and not stays:
			var l: int = stack[stack.size() - 1]
			stack.resize(stack.size() - 1)
			piece.append(l)
			var x: int = l % sx
			var y: int = (l / sx) % dim.y
			var z: int = l / sxy
			if x == 0 or y == 0 or z == 0 or x == dim.x - 1 or y == dim.y - 1 or z == dim.z - 1:
				stays = true  # reaches the edge of the search box
				break
			var g: Vector3i = lo + Vector3i(x, y, z)
			var p: Vector3 = Vector3(g) * cell
			if not free and rules.is_protected(g, p, tier):
				stays = true
				break
			for s: AABB in soft:
				if s.has_point(p):
					stays = true
			litres += clampf(0.5 - region.values[l] / cell, 0.0, 1.0) * litres_per_point
			if litres > max_litres:
				stays = true
				break
			for n: int in [l + 1, l - 1, l + sx, l - sx, l + sxy, l - sxy]:
				if state[n] == 2:
					stays = true
				elif state[n] == 0 and region.values[n] < 0.0:
					var q: Vector3 = region.origin + Vector3(n % sx, (n / sx) % dim.y, n / sxy) * cell
					if q.dot(into) <= floor_depth:
						state[n] = 1
						stack.append(n)
		if stays:
			for l: int in piece:
				state[l] = 2
			for l: int in stack:
				state[l] = 2
			stack.clear()
			continue
		var copy: Dictionary = IcePieces.copy_piece(region, piece)
		var value: float = 0.0
		for l: int in piece:
			var y_pos: float = region.origin.y + float((l / sx) % dim.y) * cell
			value += clampf(0.5 - region.values[l] / cell, 0.0, 1.0) * litres_per_point * rules.value_at(y_pos)
			state[l] = 3
		for l: int in piece:
			region.values[l] = volume.clamp_limit()
		var mid: Vector3 = (copy["origin"] as Vector3) + Vector3(copy["points"] as Vector3i) * cell * 0.5
		copy["value"] = value
		copy["shade"] = region.layer_shade(mid)
		pieces.append(copy)
	var slivers: Vector2 = PitSliverSweep.sweep(region, lo, slots, into, floor_depth, sliver_cells, rules, free,
			tier, soft, volume.clamp_limit())
	var result: IceCarveResult = IceCarveResult.new()
	result.area = area
	if not pieces.is_empty() or slivers.x > 0.0:
		volume.store_region(region, before, lo, result)
		result.area = area
	else:
		result.max_point = -Vector3i.ONE
	return {"pieces": pieces, "result": result, "slivers": slivers}


# Ice points right next to the grooves and above the cut's bottom: every
# piece the cut could have set free touches one.
static func _seeds(region: PitRegion, lo: Vector3i, slots: Array[SawSlot], into: Vector3,
		floor_depth: float) -> PackedInt32Array:
	var cell: float = region.cell_size
	var dim: Vector3i = region.points
	var near: float = cell * 2.0
	var out: PackedInt32Array = PackedInt32Array()
	for slot: SawSlot in slots:
		var b: AABB = slot.bounds().grow(near)
		var s_lo: Vector3i = (Vector3i((b.position / cell).floor()) - lo).clamp(Vector3i.ONE, dim - Vector3i.ONE * 2)
		var s_hi: Vector3i = (Vector3i((b.end / cell).ceil()) - lo).clamp(Vector3i.ONE, dim - Vector3i.ONE * 2)
		for z: int in range(s_lo.z, s_hi.z + 1):
			for y: int in range(s_lo.y, s_hi.y + 1):
				for x: int in range(s_lo.x, s_hi.x + 1):
					var l: int = x + dim.x * (y + dim.y * z)
					if region.values[l] >= 0.0:
						continue
					var p: Vector3 = region.origin + Vector3(x, y, z) * cell
					if p.dot(into) <= floor_depth and slot.distance(p) < near:
						out.append(l)
	return out
