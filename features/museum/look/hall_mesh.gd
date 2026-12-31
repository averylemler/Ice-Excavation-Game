class_name HallMesh
extends RefCounted
## Collects the triangles of the ice museum's building parts into one mesh:
## boxes, turned (lathe) columns, bands bent round an arch, vaults and cut ice
## crystals. One mesh per material keeps the whole hall cheap to draw.
## Colour alpha tells museum_ice.gdshader what is cut into the surface: PLAIN,
## BLOCKS (ice block joints) or TILES (floor tiles).
## With a `bend`, long faces are cut short and everything follows its curve.
## No game logic. Must NOT know about any feature.

const PLAIN: float = 0.0
const BLOCKS: float = 0.5
const TILES: float = 1.0
## Longest piece (m along the hall) that stays straight in a bent hall.
const STRAIGHT: float = 1.5

## Where the next parts go (moved and turned together).
var place: Transform3D = Transform3D.IDENTITY
## The curve the parts are bent along, after `place` (null = straight).
var bend: HallBend = null

var _points: PackedVector3Array = PackedVector3Array()
var _normals: PackedVector3Array = PackedVector3Array()
var _colors: PackedColorArray = PackedColorArray()
var _joints: PackedVector2Array = PackedVector2Array()  # where block joints and tiles are cut (UV)
var _color: Color = Color(1.0, 1.0, 1.0, 0.0)


## The next parts are made of ice tinted `color`, with `pattern` cut into it.
func paint(color: Color, pattern: float = PLAIN) -> HallMesh:
	_color = Color(color, pattern)
	return self


## Number of triangles so far (tests, debug).
func triangle_count() -> int:
	return _points.size() / 3


## The finished mesh (null when nothing was added).
func mesh(material: Material) -> ArrayMesh:
	if _points.is_empty():
		return null
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _points
	arrays[Mesh.ARRAY_NORMAL] = _normals
	arrays[Mesh.ARRAY_COLOR] = _colors
	arrays[Mesh.ARRAY_TEX_UV] = _joints
	var out: ArrayMesh = ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	out.surface_set_material(0, material)
	return out


## Shows the finished mesh under `parent` (null when nothing was added).
func show(parent: Node3D, title: String, material: Material, shadows: bool = true) -> MeshInstance3D:
	var shape: ArrayMesh = mesh(material)
	if shape == null:
		return null
	var view: MeshInstance3D = MeshInstance3D.new()
	view.name = title
	view.mesh = shape
	if not shadows:
		view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(view)
	return view


## A flat four-sided face a-b-c-d (in order round the edge) that looks along `n`.
func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3) -> HallMesh:
	return smooth_quad(a, b, c, d, n, n, n, n)


## A four-sided face with its own normal at each corner (curved surfaces).
func smooth_quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, na: Vector3, nb: Vector3, nc: Vector3,
		nd: Vector3) -> HallMesh:
	_tri(a, b, c, na, nb, nc)
	_tri(a, c, d, na, nc, nd)
	return self


## A flat three-sided face that looks along `n`.
func triangle(a: Vector3, b: Vector3, c: Vector3, n: Vector3) -> HallMesh:
	_tri(a, b, c, n, n, n)
	return self


## A see-through side of a light shaft: it starts at the edge a-b and its far
## edge (colour alpha 0) lies in the same place until museum_shaft.gdshader
## pushes it along the sunlight. `n` = the way out through the window.
func shaft_side(a: Vector3, b: Vector3, n: Vector3) -> HallMesh:
	var near: Color = Color(1.0, 1.0, 1.0, 1.0)
	var far: Color = Color(1.0, 1.0, 1.0, 0.0)
	_color = near
	var first: int = _points.size()
	_corner(a, n, Vector2.ZERO)
	_corner(b, n, Vector2.ZERO)
	for i: int in [1, 0, 1, 0]:
		_points.append(_points[first + i])
		_normals.append(_normals[first + i])
		_joints.append(Vector2.ZERO)
	_colors.append_array([far, near, far, far])
	return self


## A box of `size` centred at `at`.
func box(size: Vector3, at: Vector3) -> HallMesh:
	return taper_box(size, Vector2(size.x, size.z), at)


## A box whose top is `top` (x, z) wide: mouldings, buttress caps, spires.
func taper_box(size: Vector3, top: Vector2, at: Vector3) -> HallMesh:
	var h: Vector3 = size * 0.5
	var low: Array[Vector3] = []
	var high: Array[Vector3] = []
	for s: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		low.append(at + Vector3(s.x * h.x, -h.y, s.y * h.z))
		high.append(at + Vector3(s.x * top.x * 0.5, h.y, s.y * top.y * 0.5))
	for i: int in 4:
		var j: int = (i + 1) % 4
		var out: Vector3 = (low[j] - low[i]).cross(high[i] - low[i] + high[j] - low[j]).normalized()
		var mid: Vector3 = (low[i] + low[j]) * 0.5 - at
		quad(low[i], low[j], high[j], high[i], out if out.dot(Vector3(mid.x, 0.0, mid.z)) > 0.0 else -out)
	quad(low[0], low[1], low[2], low[3], Vector3.DOWN)
	if top.x > 0.001 and top.y > 0.001:
		quad(high[0], high[1], high[2], high[3], Vector3.UP)
	return self


## A shape turned round the Y axis at `foot`: `profile` lists (radius, height)
## from the bottom up. `flutes` cuts that many grooves into it. Eight sides
## or fewer stay flat.
func lathe(profile: PackedVector2Array, foot: Vector3, sides: int = 20, flutes: float = 0.0) -> HallMesh:
	var flat: bool = sides <= 8
	for i: int in profile.size() - 1:
		var p: Vector2 = profile[i]
		var q: Vector2 = profile[i + 1]
		var n: Vector2 = Vector2(q.y - p.y, p.x - q.x).normalized()
		for k: int in sides:
			var a: float = TAU * k / sides
			var b: float = TAU * (k + 1) / sides
			var ra: float = 1.0 - (flutes if k % 2 == 0 else 0.0)
			var rb: float = 1.0 - (flutes if (k + 1) % 2 == 0 else 0.0)
			var na: Vector3 = _round(n, (a + b) * 0.5 if flat else a)
			var nb: Vector3 = na if flat else _round(n, b)
			if flutes > 0.0:  # each side of a groove catches the light its own way
				var lean: float = (rb - ra) * sides * 0.12
				na = _round(n, (a + b) * 0.5 - lean)
				nb = na
			smooth_quad(foot + _round(Vector2(p.x * ra, p.y), a), foot + _round(Vector2(p.x * rb, p.y), b),
					foot + _round(Vector2(q.x * rb, q.y), b), foot + _round(Vector2(q.x * ra, q.y), a), na, nb, nb, na)
	return self


## A cut ice crystal: a six-sided drop from `top` down, widest at `waist`
## (0..1 of its length from the top).
func crystal(top: Vector3, length: float, radius: float, waist: float = 0.3) -> HallMesh:
	return lathe(PackedVector2Array([Vector2(0.0, -length), Vector2(radius, -length * waist), Vector2(0.0, 0.0)]), top, 6)


## A bar of `width` (across the outline) and `depth` (out of the wall) that
## follows `line` (wall space: x along, y up) on a wall face placed by `xf`
## (its z looks out of the wall). Arch mouldings, tracery, ribs.
func band(xf: Transform3D, line: PackedVector2Array, width: float, depth: float, closed: bool = false) -> HallMesh:
	var last: int = line.size() - 1
	var rows: Array[PackedVector3Array] = []
	var sides: PackedVector2Array = PackedVector2Array()
	for i: int in line.size():
		var before: Vector2 = line[i - 1] if i > 0 else (line[last - 1] if closed else line[0] * 2.0 - line[1])
		var after: Vector2 = line[i + 1] if i < last else (line[1] if closed else line[last] * 2.0 - line[last - 1])
		var d0: Vector2 = (line[i] - before).normalized()
		var d1: Vector2 = (after - line[i]).normalized()
		var side: Vector2 = (d0 + d1).normalized().orthogonal()
		sides.append(side)
		var reach: Vector2 = side * width * 0.5 / maxf(side.dot(d1.orthogonal()), 0.5)
		rows.append(PackedVector3Array([_flat(line[i] - reach, 0.0), _flat(line[i] - reach, depth),
				_flat(line[i] + reach, depth), _flat(line[i] + reach, 0.0)]))
	var out: Vector3 = xf.basis.z
	for i: int in last:
		var a: PackedVector3Array = rows[i]
		var b: PackedVector3Array = rows[i + 1]
		var sa: Vector3 = xf.basis * _flat(sides[i], 0.0)
		var sb: Vector3 = xf.basis * _flat(sides[i + 1], 0.0)
		quad(xf * a[1], xf * b[1], xf * b[2], xf * a[2], out)
		smooth_quad(xf * a[0], xf * b[0], xf * b[1], xf * a[1], -sa, -sb, -sb, -sa)
		smooth_quad(xf * a[2], xf * b[2], xf * b[3], xf * a[3], sa, sb, sb, sa)
	return self


## The outline of an arched opening: up one side, round the arch, down the other.
static func arch_line(centre: float, half: float, foot: float, spring: float, steps: int = 14) -> PackedVector2Array:
	var line: PackedVector2Array = PackedVector2Array([Vector2(centre - half, foot)])
	if spring <= foot:
		line.clear()
	for i: int in steps + 1:
		var a: float = PI - PI * i / steps
		line.append(Vector2(centre + cos(a) * half, spring + sin(a) * half))
	if spring > foot:
		line.append(Vector2(centre + half, foot))
	return line


## A full circle (first point repeated at the end), for band(closed).
static func ring_line(centre: Vector2, radius: float, steps: int = 16) -> PackedVector2Array:
	var line: PackedVector2Array = PackedVector2Array()
	for i: int in steps + 1:
		line.append(centre + Vector2.from_angle(TAU * i / steps) * radius)
	return line


static func _round(p: Vector2, angle: float) -> Vector3:
	return Vector3(sin(angle) * p.x, p.y, cos(angle) * p.x)


static func _flat(p: Vector2, z: float) -> Vector3:
	return Vector3(p.x, p.y, z)


# Adds a triangle, turned so its front is on the side its normals point to.
func _tri(a: Vector3, b: Vector3, c: Vector3, na: Vector3, nb: Vector3, nc: Vector3) -> void:
	var facing: Vector3 = (c - a).cross(b - a)
	if facing.length_squared() < 1e-14:
		return
	if facing.dot(na + nb + nc) > 0.0:
		_cut(place * a, place * b, place * c, place.basis * na, place.basis * nb, place.basis * nc)
	else:
		_cut(place * a, place * c, place * b, place.basis * na, place.basis * nc, place.basis * nb)


# In a bent hall, halves a triangle at its longest side along the hall until
# every piece is short enough to follow the curve. Neighbours cut a shared
# side in the same place, so no cracks open.
func _cut(a: Vector3, b: Vector3, c: Vector3, na: Vector3, nb: Vector3, nc: Vector3) -> void:
	var ab: float = absf(a.z - b.z)
	var bc: float = absf(b.z - c.z)
	var ca: float = absf(c.z - a.z)
	if bend == null or maxf(ab, maxf(bc, ca)) <= STRAIGHT:
		var n: Vector3 = (na + nb + nc).abs()
		for i: int in 3:
			var p: Vector3 = [a, b, c][i]
			var joint: Vector2 = Vector2(p.x, p.z) if n.y > 2.1 else (Vector2(p.z, p.y) if n.x > n.z else Vector2(p.x, p.y))
			_corner(p, [na, nb, nc][i] as Vector3, joint)
	elif ab >= bc and ab >= ca:
		var n: Vector3 = (na + nb).normalized()
		_cut(a, (a + b) * 0.5, c, na, n, nc)
		_cut((a + b) * 0.5, b, c, n, nb, nc)
	elif bc >= ca:
		_cut(b, c, a, nb, nc, na)
	else:
		_cut(c, a, b, nc, na, nb)


func _corner(p: Vector3, n: Vector3, joint: Vector2) -> void:
	if bend != null:
		var at: Transform3D = bend.frame(p.z)
		p = at * Vector3(p.x, p.y, 0.0)
		n = at.basis * n
	_points.append(p)
	_normals.append(n)
	_joints.append(joint)
	_colors.append(_color)
