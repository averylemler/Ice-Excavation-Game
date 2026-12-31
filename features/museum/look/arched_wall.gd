class_name ArchedWall
extends RefCounted
## One ice wall of the museum with arched openings cut through it, and the
## windows that fill them (moulding, sill, tracery, clear ice pane, light
## shaft). Wall space: x along the wall, y up, z out of the building; the
## outer face is z = 0 and the inner face z = -thickness.
## Pure builder: adds triangles to a Sheets set, holds no game state.

## The meshes the building is collected in, one per material.
class Sheets:
	var ice: HallMesh = HallMesh.new()  # walls, roof, front, floor: frosty ice
	var trim: HallMesh = HallMesh.new()  # ribs, cornices, pilasters: the same ice, but casts no shadows (cheaper)
	var pane: HallMesh = HallMesh.new()  # clear ice in the windows
	var shaft: HallMesh = HallMesh.new()  # sunlight falling in through them

	## Bends what is built next along `bend` (null = straight). Returns the
	## bend used until now.
	func bend_with(bend: HallBend) -> HallBend:
		var before: HallBend = ice.bend
		for sheet: HallMesh in [ice, trim, pane, shaft]:
			sheet.bend = bend
		return before

	## Puts what is built next at `at`.
	func place(at: Transform3D) -> void:
		for sheet: HallMesh in [ice, trim, pane, shaft]:
			sheet.place = at

## Kinds of ice, not colours: museum_ice.gdshader gives each the colour of the
## expedition's MuseumTint. PLAQUE = dark ice that text is read against.
const WALL: Color = Color(1.0, 0.0, 0.0)
const TRIM: Color = Color(0.0, 1.0, 0.0)
const DEEP: Color = Color(0.0, 0.0, 1.0)
const PLAQUE: Color = Color(0.0, 0.0, 0.0)

## Openings: {"x", "half" (half width), "sill", "spring" (where the arch starts)}.
var openings: Array[Dictionary] = []

var _sheets: Sheets = null
var _xf: Transform3D = Transform3D.IDENTITY
var _thick: float = 0.5


## A wall drawn into `sheets`, placed by `xf` (wall space to museum space).
func _init(sheets: Sheets, xf: Transform3D, thickness: float) -> void:
	_sheets = sheets
	_xf = xf
	_thick = thickness


## Cuts an arched opening (call before build()).
func open(x: float, half: float, sill: float, spring: float) -> void:
	openings.append({"x": x, "half": half, "sill": sill, "spring": spring})


## Builds the wall from x0 to x1, from y = 0 up to top(x) (func(float) -> float).
func build(x0: float, x1: float, top: Callable, curved_top: bool = false) -> void:
	_sheets.ice.paint(WALL, HallMesh.BLOCKS)
	var cuts: PackedFloat32Array = _cuts(x0, x1, curved_top)
	for i: int in cuts.size() - 1:
		var a: float = cuts[i]
		var b: float = cuts[i + 1]
		if b - a < 0.001:
			continue
		var from: Vector2 = Vector2.ZERO  # solid from here (height at a, at b) ...
		for hole: Dictionary in _holes_at((a + b) * 0.5):
			_strip(a, b, from, Vector2.ONE * (hole["sill"] as float))
			from = Vector2(_arch_y(hole, a), _arch_y(hole, b))
		_strip(a, b, from, Vector2(top.call(a) as float, top.call(b) as float))
	for hole: Dictionary in openings:
		_reveal(hole)


## Moulding round both sides of opening `index`, with a keystone.
func trim(index: int, width: float, depth: float) -> void:
	var o: Dictionary = openings[index]
	var half: float = o["half"]
	var spring: float = o["spring"]
	var inner: Transform3D = _xf * Transform3D(Basis(Vector3.UP, PI), Vector3(0.0, 0.0, -_thick))
	_sheets.ice.paint(TRIM)
	for side: float in [1.0, -1.0]:
		var face: Transform3D = _xf if side > 0.0 else inner  # x runs the other way on the inner face
		var x: float = (o["x"] as float) * side
		_sheets.ice.band(face, HallMesh.arch_line(x, half + width * 0.5, o["sill"] as float, spring), width, depth)
		_sheets.ice.place = face
		_sheets.ice.taper_box(Vector3(width * 0.8, width * 1.7, depth * 2.2), Vector2(width * 1.25, depth * 2.2),
				Vector3(x, spring + half + width * 0.6, depth * 0.6))
		_sheets.ice.place = Transform3D.IDENTITY


## Fills opening `index` with a window: sill, tracery (two lights under a
## round eye), a clear ice pane and the shaft of light behind it.
func window(index: int) -> void:
	var o: Dictionary = openings[index]
	var x: float = o["x"]
	var half: float = o["half"]
	var sill: float = o["sill"]
	var spring: float = o["spring"]
	var bar: float = clampf(half * 0.11, 0.07, 0.16)
	var back: Transform3D = _xf * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, -_thick * 0.5 - bar * 0.5))
	var ice: HallMesh = _sheets.ice.paint(TRIM)
	ice.band(back, HallMesh.arch_line(x, half - bar * 0.5, sill, spring), bar, bar)
	if spring > sill + 0.5:
		var eye: float = half * 0.3
		for s: float in [-0.5, 0.5]:
			ice.band(back, HallMesh.arch_line(x + s * half, half * 0.5 - bar * 0.25, sill, spring - half * 0.25, 10), bar, bar)
			for k: int in range(1, 3):
				var y: float = lerpf(sill, spring - half * 0.25, k / 3.0)
				ice.band(back, PackedVector2Array([Vector2(x + s * half - half * 0.5, y), Vector2(x + s * half + half * 0.5, y)]), bar * 0.6, bar * 0.8)
		ice.band(back, HallMesh.ring_line(Vector2(x, spring + half * 0.52), eye), bar, bar, true)
	else:  # a half-round fan window
		for k: int in range(1, 6):
			var ray: Vector2 = Vector2.from_angle(PI * k / 6.0)
			ice.band(back, PackedVector2Array([Vector2(x, spring) + ray * half * 0.3, Vector2(x, spring) + ray * half]), bar, bar)
		ice.band(back, HallMesh.arch_line(x, half * 0.3, spring, spring, 8), bar, bar)
	ice.place = _xf
	ice.box(Vector3(half * 2.0 + 0.5, 0.16, _thick + 0.36), Vector3(x, sill - 0.08, -_thick * 0.5))
	ice.place = Transform3D.IDENTITY
	_pane(HallMesh.arch_line(x, half, sill, spring))


# The clear ice sheet in a window and the sides of its light shaft.
func _pane(line: PackedVector2Array) -> void:
	var z: float = -_thick * 0.5
	var out: Vector3 = _xf.basis.z
	var middle: Vector2 = (line[0] + line[-1]) * 0.5
	for i: int in line.size() - 1:
		_sheets.pane.triangle(_xf * _at(middle, z), _xf * _at(line[i], z), _xf * _at(line[i + 1], z), out)
		_sheets.shaft.shaft_side(_xf * _at(line[i], -_thick), _xf * _at(line[i + 1], -_thick), out)


func _strip(a: float, b: float, low: Vector2, high: Vector2) -> void:
	if high.x - low.x < 0.001 and high.y - low.y < 0.001:
		return
	var out: Vector3 = _xf.basis.z
	for z: float in [0.0, -_thick]:
		_sheets.ice.quad(_xf * Vector3(a, low.x, z), _xf * Vector3(b, low.y, z), _xf * Vector3(b, high.y, z),
				_xf * Vector3(a, high.x, z), out if z == 0.0 else -out)


# The inside of an opening, through the thickness of the wall.
func _reveal(o: Dictionary) -> void:
	_sheets.ice.paint(WALL)
	var line: PackedVector2Array = HallMesh.arch_line(o["x"] as float, o["half"] as float, o["sill"] as float, o["spring"] as float)
	var centre: Vector2 = Vector2(o["x"] as float, o["spring"] as float)
	for i: int in line.size() - 1:
		var na: Vector3 = _xf.basis * _at(_inward(line[i], centre), 0.0)
		var nb: Vector3 = _xf.basis * _at(_inward(line[i + 1], centre), 0.0)
		_sheets.ice.smooth_quad(_xf * _at(line[i], 0.0), _xf * _at(line[i + 1], 0.0), _xf * _at(line[i + 1], -_thick),
				_xf * _at(line[i], -_thick), na, nb, nb, na)


static func _inward(p: Vector2, centre: Vector2) -> Vector2:
	return Vector2(signf(centre.x - p.x), 0.0) if p.y <= centre.y else (centre - p).normalized()


static func _at(p: Vector2, z: float) -> Vector3:
	return Vector3(p.x, p.y, z)


# Where the wall is split along x: opening edges, arch steps, a curved top.
func _cuts(x0: float, x1: float, curved: bool) -> PackedFloat32Array:
	var cuts: PackedFloat32Array = PackedFloat32Array([x0, x1])
	for o: Dictionary in openings:
		for i: int in 15:
			cuts.append((o["x"] as float) + cos(PI * i / 14.0) * (o["half"] as float))
	if curved:
		for i: int in range(1, 32):  # closer together near the ends, where the vault is steep
			cuts.append((x0 + x1) * 0.5 - cos(PI * i / 32.0) * (x1 - x0) * 0.5)
	cuts.sort()
	return cuts


# The openings above x, lowest first.
func _holes_at(x: float) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for o: Dictionary in openings:
		if absf(x - (o["x"] as float)) < (o["half"] as float):
			out.append(o)
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return (a["sill"] as float) < (b["sill"] as float))
	return out


static func _arch_y(o: Dictionary, x: float) -> float:
	var half: float = o["half"]
	var d: float = clampf(x - (o["x"] as float), -half, half)
	return (o["spring"] as float) + sqrt(maxf(half * half - d * d, 0.0))
