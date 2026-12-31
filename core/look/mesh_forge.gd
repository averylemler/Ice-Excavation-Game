class_name MeshForge
extends ForgeSurface
## Builds one detailed mesh out of many parts: boxes with worn, rounded
## edges, turned (lathe) shapes, bent tubes, cut plates and drill threads.
## Every part is painted with a Finish, so a whole tool or machine is drawn
## in one go with one material (worn_look.gdshader).
## Use: MeshForge.new().paint(&"red").box(...).paint(&"steel").rod(...).
## Shapes that move are separate meshes. No game logic. Must NOT know about
## any feature.

## Materials: hand tools, machines outdoors (snow on top), their turning parts.
const TOOL: ShaderMaterial = preload("res://data/look/worn_tool.tres")
const MACHINE: ShaderMaterial = preload("res://data/look/worn_machine.tres")
const MOVING_PART: ShaderMaterial = preload("res://data/look/worn_moving_part.tres")

static var _kept: Dictionary[String, ArrayMesh] = {}


## The mesh called `key`, made the first time by `make` (func(f: MeshForge))
## and shared by every copy after that.
static func kept(key: String, material: Material, make: Callable) -> ArrayMesh:
	if not _kept.has(key):
		var forge: MeshForge = MeshForge.new()
		make.call(forge)
		_kept[key] = forge.mesh(material)
	return _kept[key]


## The next parts are made of `finish` (a name in Finish.ALL).
func paint(finish: StringName) -> MeshForge:
	var f: Array = Finish.ALL[finish]
	_color = f[0]
	_surface = Vector2(f[1] as float, f[2] as float)
	_extra = Vector2(f[3] as float, f[4] as float)
	_wears = not Finish.SOFT.has(finish)
	return self


## The next parts are painted in any `color`.
func tint(color: Color) -> MeshForge:
	_color = color
	_surface = Vector2(0.0, 0.4)
	_extra = Vector2.ZERO
	_wears = true
	return self


## The next parts are placed from `pos`, turned by `degrees`, stretched by
## `stretch`. at() puts it back.
func at(pos: Vector3 = Vector3.ZERO, degrees: Vector3 = Vector3.ZERO, stretch: Vector3 = Vector3.ONE) -> MeshForge:
	_place = Transform3D(_turn(degrees) * Basis.from_scale(stretch), pos)
	return self


## A box of `size` centred at `pos`, edges cut off by `bevel` (-1 = a tenth
## of its thinnest side).
func box(size: Vector3, pos: Vector3, bevel: float = -1.0, degrees: Vector3 = Vector3.ZERO) -> MeshForge:
	var thin: float = minf(size.x, minf(size.y, size.z))
	var cut: float = thin * 0.1 if bevel < 0.0 else minf(bevel, thin * 0.49)
	var inner: Vector3 = size * 0.5 - Vector3.ONE * cut
	var xf: Transform3D = Transform3D(_turn(degrees), pos)
	# The corner `s` as it lies on the face that looks along `axis`.
	var corner: Callable = func(s: Vector3, axis: int) -> Vector3:
		var p: Vector3 = s * inner
		p[axis] += s[axis] * cut
		return xf * p
	for axis: int in 3:
		var u: int = (axis + 1) % 3
		var v: int = (axis + 2) % 3
		for side: float in [-1.0, 1.0]:
			var ring: Array[Vector3] = []
			for uv: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
				var s: Vector3 = Vector3.ZERO
				s[axis] = side
				s[u] = uv.x
				s[v] = uv.y
				ring.append(s)
			var n: Vector3 = xf.basis * _axis(axis, side)
			_quad(corner.call(ring[0], axis) as Vector3, corner.call(ring[1], axis) as Vector3,
					corner.call(ring[2], axis) as Vector3, corner.call(ring[3], axis) as Vector3, n, n, n, n, 0.0)
			if cut <= 0.0:
				continue
			for other: float in [-1.0, 1.0]:  # the edge between this face and the next one round
				var a: Vector3 = _axis(axis, side) + _axis(u, other) - _axis(v, 1.0)
				var b: Vector3 = _axis(axis, side) + _axis(u, other) + _axis(v, 1.0)
				var m: Vector3 = xf.basis * _axis(u, other)
				_quad(corner.call(a, axis) as Vector3, corner.call(b, axis) as Vector3,
						corner.call(b, u) as Vector3, corner.call(a, u) as Vector3, n, n, m, m, 1.0)
	if cut > 0.0:
		for i: int in 8:
			var s: Vector3 = Vector3(1.0 if i & 1 else -1.0, 1.0 if i & 2 else -1.0, 1.0 if i & 4 else -1.0)
			_tri(corner.call(s, 0) as Vector3, corner.call(s, 1) as Vector3, corner.call(s, 2) as Vector3,
					xf.basis * _axis(0, s.x), xf.basis * _axis(1, s.y), xf.basis * _axis(2, s.z), 1.0, 1.0, 1.0)
	return self


## A shape turned on a lathe round the Y axis: `profile` lists (radius,
## height) from the bottom up. Go back down inside it to make it hollow.
## Open ends are closed. Six sides or fewer stay flat (nuts, bolts).
func lathe(profile: PackedVector2Array, pos: Vector3 = Vector3.ZERO, degrees: Vector3 = Vector3.ZERO, sides: int = 16) -> MeshForge:
	var line: PackedVector2Array = profile.duplicate()
	if line[0].x > 0.0 and line[0] != line[-1]:
		line.insert(0, Vector2(0.0, line[0].y))
	if line[-1].x > 0.0 and line[0] != line[-1]:
		line.append(Vector2(0.0, line[-1].y))
	var xf: Transform3D = Transform3D(_turn(degrees), pos)
	var widest: float = 0.0
	for p: Vector2 in line:
		widest = maxf(widest, p.x)
	var runs: PackedVector2Array = PackedVector2Array()  # each stretch's normal, as long as the stretch
	for i: int in line.size() - 1:
		var step: Vector2 = line[i + 1] - line[i]
		runs.append(Vector2(step.y, -step.x))
	for i: int in runs.size():
		var n: Vector2 = runs[i].normalized()
		if n == Vector2.ZERO:
			continue
		var low: Vector2 = _blend(n, runs[i], runs[i - 1] if i > 0 else Vector2.ZERO)
		var high: Vector2 = _blend(n, runs[i], runs[i + 1] if i < runs.size() - 1 else Vector2.ZERO)
		var worn: float = 1.0 if absf(n.x * n.y) > 0.2 and runs[i].length() < widest * 0.3 else 0.0
		for k: int in sides:
			var a: float = TAU * k / sides
			var b: float = TAU * (k + 1) / sides
			var na: float = (a + b) * 0.5 if sides <= 6 else a
			var nb: float = na if sides <= 6 else b
			_quad(xf * _round(line[i], a), xf * _round(line[i], b), xf * _round(line[i + 1], b), xf * _round(line[i + 1], a),
					xf.basis * _round(low, na), xf.basis * _round(low, nb), xf.basis * _round(high, nb), xf.basis * _round(high, na), worn)
	return self


## A cylinder or cone standing on `foot`, with a cut edge.
func drum(bottom: float, top: float, height: float, foot: Vector3, degrees: Vector3 = Vector3.ZERO, sides: int = 16,
		bevel: float = -1.0) -> MeshForge:
	var cut: float = minf(minf(bottom, top), height) * 0.12 if bevel < 0.0 else bevel
	return lathe(PackedVector2Array([Vector2(maxf(bottom - cut, 0.0), 0.0), Vector2(bottom, cut), Vector2(top, height - cut),
			Vector2(maxf(top - cut, 0.0), height)]), foot, degrees, sides)


## A round bar from `a` to `b` (radius `r`, or tapering to `r_end`).
func rod(a: Vector3, b: Vector3, r: float, r_end: float = -1.0, sides: int = 10) -> MeshForge:
	return tube([a, b], r, sides, r_end)


## A ball (or a lens or egg: `size` is the full width, height, depth).
func ball(size: Vector3, pos: Vector3, sides: int = 14) -> MeshForge:
	var line: PackedVector2Array = PackedVector2Array()
	var rings: int = maxi(4, sides / 2)
	for i: int in rings + 1:
		var a: float = PI * i / rings
		line.append(Vector2(sin(a) * 0.5 if i % rings != 0 else 0.0, -cos(a) * 0.5))
	var before: Transform3D = _place
	_place = _place * Transform3D(Basis.from_scale(size), pos)
	lathe(line, Vector3.ZERO, Vector3.ZERO, sides)
	_place = before
	return self


## A ring round the Y axis: `r` to the middle of a wire `wire` thick.
func ring(r: float, wire: float, pos: Vector3, degrees: Vector3 = Vector3.ZERO, sides: int = 20) -> MeshForge:
	var line: PackedVector2Array = PackedVector2Array()
	for i: int in 9:
		line.append(Vector2(r + cos(TAU * (i % 8) / 8.0) * wire, sin(TAU * (i % 8) / 8.0) * wire))
	var before: bool = _wears
	_wears = false  # round all over: no edge to chip
	lathe(line, pos, degrees, sides)
	_wears = before
	return self


## A pipe, hose or handle through `path`. Give bends enough points, or make
## them with MeshForge.curve().
func tube(path: PackedVector3Array, r: float, sides: int = 8, r_end: float = -1.0) -> MeshForge:
	var last: int = path.size() - 1
	var side: Vector3 = Vector3.ZERO
	var rows: Array[PackedVector3Array] = []
	var outs: Array[PackedVector3Array] = []
	for i: int in path.size():
		var along: Vector3 = (path[mini(i + 1, last)] - path[maxi(i - 1, 0)]).normalized()
		if i == 0:
			side = along.cross(Vector3.UP if absf(along.y) < 0.9 else Vector3.RIGHT)
		side = (side - along * side.dot(along)).normalized()
		var up: Vector3 = along.cross(side)
		var radius: float = r if r_end < 0.0 else lerpf(r, r_end, float(i) / last)
		var row: PackedVector3Array = PackedVector3Array()
		var out: PackedVector3Array = PackedVector3Array()
		for k: int in sides:
			var n: Vector3 = side * cos(TAU * k / sides) + up * sin(TAU * k / sides)
			out.append(n)
			row.append(path[i] + n * radius)
		rows.append(row)
		outs.append(out)
	for i: int in last:
		for k: int in sides:
			var j: int = (k + 1) % sides
			_quad(rows[i][k], rows[i][j], rows[i + 1][j], rows[i + 1][k], outs[i][k], outs[i][j], outs[i + 1][j], outs[i + 1][k], 0.0)
	for end: int in [0, last]:
		var n: Vector3 = (path[end] - path[1 if end == 0 else last - 1]).normalized()
		for k: int in range(1, sides - 1):
			_tri(rows[end][0], rows[end][k], rows[end][k + 1], n, n, n, 0.0, 0.0, 0.0)
	return self


## A flat piece cut to `outline` (x, y), `thick` along z, with its edge
## ground down by `bevel` (wide = a blade).
func plate(outline: PackedVector2Array, thick: float, pos: Vector3 = Vector3.ZERO, bevel: float = 0.0,
		degrees: Vector3 = Vector3.ZERO) -> MeshForge:
	var line: PackedVector2Array = outline.duplicate()
	if Geometry2D.is_polygon_clockwise(line):
		line.reverse()
	var count: int = line.size()
	var xf: Transform3D = Transform3D(_turn(degrees), pos)
	var outs: PackedVector2Array = PackedVector2Array()  # each edge's normal
	for i: int in count:
		var step: Vector2 = line[(i + 1) % count] - line[i]
		outs.append(Vector2(step.y, -step.x).normalized())
	var face: PackedVector2Array = PackedVector2Array()
	for i: int in count:
		var n: Vector2 = outs[i - 1] + outs[i]
		face.append(line[i] - n * bevel / maxf(n.length_squared() * 0.5, 0.35))
	var half: float = thick * 0.5
	var rim: float = maxf(half - bevel, 0.0)
	var index: PackedInt32Array = Geometry2D.triangulate_polygon(face)
	for z: float in [-1.0, 1.0]:
		var n: Vector3 = xf.basis * Vector3(0.0, 0.0, z)
		for i: int in range(0, index.size(), 3):
			_tri(xf * _flat(face[index[i]], half * z), xf * _flat(face[index[i + 1]], half * z),
					xf * _flat(face[index[i + 2]], half * z), n, n, n, 0.0, 0.0, 0.0)
		for i: int in count if bevel > 0.0 else 0:
			var j: int = (i + 1) % count
			var tilt: Vector3 = xf.basis * Vector3(outs[i].x, outs[i].y, z * bevel / maxf(half - rim, 0.0001)).normalized()
			_quad(xf * _flat(face[i], half * z), xf * _flat(face[j], half * z), xf * _flat(line[j], rim * z), xf * _flat(line[i], rim * z),
					tilt, tilt, tilt, tilt, 0.7)
	for i: int in count if rim > 0.0 else 0:
		var j: int = (i + 1) % count
		var a: Vector2 = _blend(outs[i], outs[i], outs[i - 1])
		var b: Vector2 = _blend(outs[i], outs[i], outs[j])
		_quad(xf * _flat(line[i], -rim), xf * _flat(line[j], -rim), xf * _flat(line[j], rim), xf * _flat(line[i], rim),
				xf.basis * _flat(a, 0.0), xf.basis * _flat(b, 0.0), xf.basis * _flat(b, 0.0), xf.basis * _flat(a, 0.0), 0.0)
	return self


## A screw thread round the Y axis from `foot` up: `turns` turns over
## `height`, from radius `inner` out to `outer` (tapering to `outer_end`).
func thread(inner: float, outer: float, outer_end: float, height: float, turns: float, thick: float, foot: Vector3) -> MeshForge:
	var steps: int = ceili(turns * 14.0)
	for i: int in steps:
		var f: Array[float] = [float(i) / steps, float(i + 1) / steps]
		var low: PackedVector3Array = PackedVector3Array()
		var high: PackedVector3Array = PackedVector3Array()
		for t: float in f:
			for r: float in [inner, maxf(lerpf(outer, outer_end, t), inner)]:
				var p: Vector3 = foot + _round(Vector2(r, height * t), TAU * turns * t)
				low.append(p)
				high.append(p + Vector3.UP * thick)
		var out: Vector3 = _round(Vector2(1.0, 0.0), TAU * turns * f[0])
		_quad(high[0], high[1], high[3], high[2], Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP, 0.0)
		_quad(low[0], low[1], low[3], low[2], Vector3.DOWN, Vector3.DOWN, Vector3.DOWN, Vector3.DOWN, 0.0)
		_quad(low[1], low[3], high[3], high[1], out, out, out, out, 1.0)
	return self


## Shows `shape` under `parent` at `pos`.
static func show(parent: Node3D, shape: Mesh, title: String = "Body", pos: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var view: MeshInstance3D = MeshInstance3D.new()
	view.name = title
	view.mesh = shape
	view.position = pos
	parent.add_child(view)
	return view


## A smooth line through `knots`, `steps` points per stretch (for tube()).
static func curve(knots: PackedVector3Array, steps: int = 5) -> PackedVector3Array:
	var out: PackedVector3Array = PackedVector3Array()
	var last: int = knots.size() - 1
	for i: int in last:
		for k: int in steps:
			out.append(knots[i].cubic_interpolate(knots[i + 1], knots[maxi(i - 1, 0)], knots[mini(i + 2, last)], float(k) / steps))
	out.append(knots[last])
	return out
