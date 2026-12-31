class_name MuseumEntrance
## The entrance hall: a small vaulted hall that stands out from the middle of
## the crescent toward the camp, behind the grand front (MuseumFacade). The
## owl waits in it, and an archway leads on into the main hall under the
## chandelier. Straight, while the hall behind it is bent, so its roof and
## walls end where they meet the curved wall and roof.
## Pure builder: adds triangles to ArchedWall.Sheets.

const STEPS: int = 24


## The entrance hall's measures. It runs back from the front door (z = 0).
static func hall(config: MuseumConfig) -> HallShell.Hall:
	var out: HallShell.Hall = HallShell.Hall.new()
	out.length = config.entrance_length
	out.width = config.entrance_width - config.wall_thickness * 2.0
	out.height = config.wall_height
	out.rise = config.entrance_rise
	out.thickness = config.wall_thickness
	out.window_half = config.entrance_window_half
	out.window_sill = config.window_sill
	out.window_spring = config.window_spring
	return out


## Builds it in front of `main`, whose middle is bent along `bend`.
static func build(parent: Node3D, sheets: ArchedWall.Sheets, config: MuseumConfig, main: HallShell.Hall, bend: HallBend) -> void:
	var own: HallShell.Hall = hall(config)
	MuseumFacade.build(parent, sheets, own, config.door_size, config.sign_material)
	var a: float = own.width * 0.5
	for side: float in [-1.0, 1.0]:
		var long: float = -meets(main, bend, side * (a + own.thickness * 0.5)) + own.thickness * 0.5
		var wall: ArchedWall = ArchedWall.new(sheets, Transform3D(Basis(Vector3.UP, PI * 0.5 * side),
				Vector3(side * (a + own.thickness), 0.0, 0.0)), own.thickness)
		wall.open(side * (long + 0.9) * 0.5, own.window_half, own.window_sill, own.window_spring)
		wall.build(minf(side * long, 0.0), maxf(side * long, 0.0), func(_x: float) -> float: return own.height)
		wall.trim(0, 0.2, 0.09)
		wall.window(0)
		sheets.trim.paint(ArchedWall.TRIM)
		sheets.trim.box(Vector3(0.36, 0.2, long), Vector3(side * (a - 0.18), own.height - 0.16, -long * 0.5))
		sheets.trim.box(Vector3(0.36, 0.3, long), Vector3(side * (a + own.thickness + 0.18), own.height - 0.1, -long * 0.5))
	_roof(sheets, own, main, bend)
	_floor(sheets.ice, own, main, bend)


## The z where the outside of the main hall's pit-side wall passes x.
static func meets(main: HallShell.Hall, bend: HallBend, x: float) -> float:
	return bend.z_where(x, -main.width * 0.5 - main.thickness, -main.length * 0.5)


# The vault with the wall that closes it, and the roof, which runs on until it
# is inside the main hall's roof.
static func _roof(sheets: ArchedWall.Sheets, own: HallShell.Hall, main: HallShell.Hall, bend: HallBend) -> void:
	var inner: Vector2 = Vector2(own.width * 0.5, own.rise)
	var outer: Vector2 = Vector2(inner.x + own.thickness, own.rise + HallShell.ROOF)
	var edge: float = main.width * 0.5 + main.thickness
	var ends: PackedFloat32Array = PackedFloat32Array()
	var far: PackedFloat32Array = PackedFloat32Array()
	for i: int in STEPS + 1:
		var p: Vector2 = Vector2.from_angle(PI * i / STEPS)
		ends.append(meets(main, bend, p.x * inner.x))
		var up: float = p.y * outer.y / (main.rise + HallShell.ROOF)
		far.append(bend.z_where(p.x * outer.x, -edge * sqrt(maxf(1.0 - up * up, 0.0)), -main.length * 0.5) - 0.25)
	for i: int in STEPS:
		var p: Vector2 = Vector2.from_angle(PI * i / STEPS)
		var q: Vector2 = Vector2.from_angle(PI * (i + 1) / STEPS)
		var pn: Vector3 = Vector3(p.x / inner.x, p.y / inner.y, 0.0).normalized()
		var qn: Vector3 = Vector3(q.x / inner.x, q.y / inner.y, 0.0).normalized()
		var a: Vector3 = Vector3(p.x * inner.x, own.height + p.y * inner.y, 0.0)
		var b: Vector3 = Vector3(q.x * inner.x, own.height + q.y * inner.y, 0.0)
		var za: Vector3 = Vector3(0.0, 0.0, ends[i])
		var zb: Vector3 = Vector3(0.0, 0.0, ends[i + 1])
		sheets.trim.paint(ArchedWall.WALL)
		sheets.trim.smooth_quad(a, b, b + zb, a + za, -pn, -qn, -qn, -pn)
		sheets.ice.paint(ArchedWall.WALL, HallMesh.BLOCKS)
		sheets.ice.quad(a + za, b + zb, Vector3(b.x, own.height, ends[i + 1]), Vector3(a.x, own.height, ends[i]), Vector3.BACK)
		var c: Vector3 = Vector3(p.x * outer.x, own.height + p.y * outer.y, 0.0)
		var d: Vector3 = Vector3(q.x * outer.x, own.height + q.y * outer.y, 0.0)
		sheets.ice.paint(ArchedWall.TRIM)
		sheets.ice.smooth_quad(c, d, d + Vector3(0.0, 0.0, far[i + 1]), c + Vector3(0.0, 0.0, far[i]), pn, qn, qn, pn)
	var rib: PackedVector2Array = PackedVector2Array()
	for i: int in STEPS + 1:
		var p: Vector2 = Vector2.from_angle(PI - PI * i / STEPS)
		rib.append(Vector2(p.x * inner.x, own.height + p.y * inner.y))
	sheets.trim.paint(ArchedWall.TRIM)
	for z: float in [-own.thickness - 0.4, -own.length * 0.62]:
		sheets.trim.band(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, z - 0.17)), rib, 0.34, 0.34)


static func _floor(ice: HallMesh, own: HallShell.Hall, main: HallShell.Hall, bend: HallBend) -> void:
	var half: float = own.width * 0.5 + own.thickness
	for i: int in 12:
		var a: float = lerpf(-half, half, i / 12.0)
		var b: float = lerpf(-half, half, (i + 1) / 12.0)
		ice.paint(ArchedWall.TRIM, HallMesh.TILES)
		ice.quad(Vector3(a, 0.0, 0.0), Vector3(b, 0.0, 0.0), Vector3(b, 0.0, meets(main, bend, b)), Vector3(a, 0.0, meets(main, bend, a)), Vector3.UP)
