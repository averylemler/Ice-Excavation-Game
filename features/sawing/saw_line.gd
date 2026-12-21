class_name SawLine
## Turns a line the player drew into the grooves a saw cuts (SawSlot): drops
## bends too small to matter, picks the blade direction (into the surface)
## and one flat bottom for the whole cut. Pure math, same on every PC.
## Must NOT change ice.


## Total length of a polyline.
static func length(points: PackedVector3Array) -> float:
	var total: float = 0.0
	for i: int in range(1, points.size()):
		total += points[i - 1].distance_to(points[i])
	return total


## The polyline without points that bend it less than `tolerance` (m)
## (Ramer-Douglas-Peucker). Keeps the first and last point.
static func simplify(points: PackedVector3Array, tolerance: float) -> PackedVector3Array:
	if points.size() <= 2:
		return points
	var keep: PackedByteArray = PackedByteArray()
	keep.resize(points.size())
	keep[0] = 1
	keep[points.size() - 1] = 1
	var spans: Array[Vector2i] = [Vector2i(0, points.size() - 1)]
	while not spans.is_empty():
		var span: Vector2i = spans.pop_back()
		var worst: float = -1.0
		var at: int = -1
		for i: int in range(span.x + 1, span.y):
			var d: float = _to_segment(points[i], points[span.x], points[span.y])
			if d > worst:
				worst = d
				at = i
		if at >= 0 and worst > tolerance:
			keep[at] = 1
			spans.append(Vector2i(span.x, at))
			spans.append(Vector2i(at, span.y))
	var out: PackedVector3Array = PackedVector3Array()
	for i: int in points.size():
		if keep[i] == 1:
			out.append(points[i])
	return out


## Blade direction for a line drawn on surfaces with these normals: straight
## into the average surface (down for a line on a floor).
static func into_from(normals: PackedVector3Array) -> Vector3:
	var sum: Vector3 = Vector3.ZERO
	for n: Vector3 in normals:
		sum += n
	return -sum.normalized() if sum.length_squared() > 0.0001 else Vector3.DOWN


## Depth (position.dot(into)) of the surface a line was drawn on: the
## median depth of its points, so the few points of a line that dip into
## older grooves don't count (B-042).
static func surface_of(points: PackedVector3Array, into: Vector3) -> float:
	if points.is_empty():
		return 0.0
	var depths: PackedFloat32Array = PackedFloat32Array()
	for p: Vector3 in points:
		depths.append(p.dot(into))
	depths.sort()
	return depths[depths.size() / 2]


## Depth (position.dot(into)) of the cut's flat bottom: `depth` below the
## surface the line was drawn on (surface_of).
static func bottom_of(points: PackedVector3Array, into: Vector3, depth: float) -> float:
	return surface_of(points, into) + depth


## The line with every point that dipped more than `tolerance` (m) below its
## surface (into an older groove) lifted back up to it, so the line stays
## straight across grooves and simplify() keeps only real bends (B-042).
static func flatten(points: PackedVector3Array, into: Vector3, tolerance: float) -> PackedVector3Array:
	var surface: float = surface_of(points, into)
	var out: PackedVector3Array = PackedVector3Array()
	for p: Vector3 in points:
		var below: float = p.dot(into) - surface
		out.append(p - into * below if below > tolerance else p)
	return out


## The line with each end stretched up to `reach` (m) further along its
## last piece when that meets air `probe` (m) under the surface (an older
## groove or a hole), so a line that stops just short of another cut still
## closes the cell (B-042). is_air(point) -> bool tests a point.
static func snap_ends(points: PackedVector3Array, into: Vector3, probe: float, reach: float, step: float,
		is_air: Callable) -> PackedVector3Array:
	if points.size() < 2 or reach <= 0.0:
		return points
	var out: PackedVector3Array = points.duplicate()
	for end: int in 2:
		var tip: Vector3 = out[0] if end == 0 else out[out.size() - 1]
		var from: Vector3 = tip
		for i: int in range(1, out.size()):  # the nearest point at least a step back
			from = out[i] if end == 0 else out[out.size() - 1 - i]
			if from.distance_to(tip) >= step:
				break
		var dir: Vector3 = tip - from
		dir -= into * dir.dot(into)
		if dir.length() < 0.001:
			continue
		dir = dir.normalized()
		var t: float = step
		while t <= reach + 0.0001:
			if is_air.call(tip + dir * t + into * probe):
				if end == 0:
					out.insert(0, tip + dir * t)
				else:
					out.append(tip + dir * t)
				break
			t += step
	return out


## One groove per segment, from `lift` above its points down to `bottom`.
static func slots(points: PackedVector3Array, into: Vector3, bottom: float, lift: float,
		half_kerf: float) -> Array[SawSlot]:
	var out: Array[SawSlot] = []
	for i: int in range(1, points.size()):
		var a: Vector3 = points[i - 1]
		var b: Vector3 = points[i]
		var top: float = minf(a.dot(into), b.dot(into)) - lift
		out.append(SawSlot.create(a, b, into, top, bottom, half_kerf))
	if points.size() == 1:
		out.append(SawSlot.create(points[0], points[0], into, points[0].dot(into) - lift, bottom, half_kerf))
	return out


static func _to_segment(p: Vector3, a: Vector3, b: Vector3) -> float:
	var ab: Vector3 = b - a
	var len2: float = ab.length_squared()
	var t: float = 0.0 if len2 <= 0.0 else clampf((p - a).dot(ab) / len2, 0.0, 1.0)
	return p.distance_to(a + ab * t)
