class_name HallEnd
## The round end of a museum hall: a half circle of tall arched windows under
## half a dome, so the building has no square corners. It continues the hall's
## walls, vault and roof (HallShell), with the same ice and mouldings.
## Pure builder: adds triangles to ArchedWall.Sheets.

const DOME_STEPS: int = 12


## A hall as long as the round wall and 0 wide: bent round the end, its right
## wall is the round wall (what stands on it: lamps, what players bump into).
static func wall_of(hall: HallShell.Hall) -> HallShell.Hall:
	var wall: HallShell.Hall = HallShell.Hall.new()
	wall.length = PI * hall.width * 0.5
	wall.width = 0.0
	wall.height = hall.height
	wall.thickness = hall.thickness
	wall.bay = hall.bay
	wall.window_half = hall.window_half
	wall.window_sill = hall.window_sill
	wall.window_spring = hall.window_spring
	return wall


## Builds the end of `hall` at `end` (where the hall stops; the end sticks out
## along its -z).
static func build(sheets: ArchedWall.Sheets, hall: HallShell.Hall, end: Transform3D) -> void:
	var wall: HallShell.Hall = wall_of(hall)
	var along: HallBend = sheets.bend_with(HallBend.round_end(end, hall.width * 0.5))
	HallShell.side_wall(sheets, wall, 1.0)
	for i: int in range(1, wall.bays()):
		HallShell.pier(sheets.trim, wall, 1.0, -i * wall.bay_length(), true)
	sheets.bend_with(null)
	sheets.place(end)
	_dome(sheets, hall, wall.bays())
	_floor(sheets.ice, hall)
	sheets.place(Transform3D.IDENTITY)
	sheets.bend_with(along)


static func _dome(sheets: ArchedWall.Sheets, hall: HallShell.Hall, bays: int) -> void:
	var a: float = hall.width * 0.5
	var sides: int = bays * 5
	for inner: bool in [true, false]:
		var size: Vector2 = Vector2(a, hall.rise) if inner else Vector2(a + hall.thickness, hall.rise + HallShell.ROOF)
		var ice: HallMesh = sheets.trim if inner else sheets.ice
		ice.paint(ArchedWall.WALL if inner else ArchedWall.TRIM)
		var way: float = -1.0 if inner else 1.0
		for k: int in sides:
			var p: float = PI * k / sides
			var q: float = PI * (k + 1) / sides
			for i: int in DOME_STEPS:
				var t: float = PI * 0.5 * i / DOME_STEPS
				var u: float = PI * 0.5 * (i + 1) / DOME_STEPS
				ice.smooth_quad(_on(hall, size, p, t), _on(hall, size, q, t), _on(hall, size, q, u), _on(hall, size, p, u),
						_out(size, p, t) * way, _out(size, q, t) * way, _out(size, q, u) * way, _out(size, p, u) * way)
	for i: int in range(1, bays):
		var angle: float = PI * i / bays
		var under: PackedVector2Array = PackedVector2Array()
		var over: PackedVector2Array = PackedVector2Array()
		for k: int in DOME_STEPS + 1:
			var t: float = PI * 0.5 * k / DOME_STEPS
			under.append(Vector2(cos(t) * a, hall.height + sin(t) * hall.rise))
			over.append(Vector2(cos(t) * (a + hall.thickness), hall.height + sin(t) * (hall.rise + HallShell.ROOF)))
		var turn: Basis = Basis(Vector3.UP, angle)
		sheets.trim.paint(ArchedWall.TRIM)
		sheets.trim.band(Transform3D(turn, turn.z * -0.18), under, 0.36, 0.36)
		sheets.trim.band(Transform3D(turn, turn.z * -0.15), over, 0.3, 0.3)


static func _floor(ice: HallMesh, hall: HallShell.Hall) -> void:
	var r: float = hall.width * 0.5 + hall.thickness
	for k: int in 32:
		var p: Vector3 = Vector3(cos(PI * k / 32.0), 0.0, -sin(PI * k / 32.0))
		var q: Vector3 = Vector3(cos(PI * (k + 1) / 32.0), 0.0, -sin(PI * (k + 1) / 32.0))
		ice.paint(ArchedWall.TRIM, HallMesh.TILES)
		ice.triangle(Vector3.ZERO, p * r, q * r, Vector3.UP)
		ice.paint(ArchedWall.DEEP)
		var low: Vector3 = Vector3.DOWN * 0.3
		ice.quad(p * r, q * r, q * r + low, p * r + low, (p + q).normalized())


# A point of the dome: `round` = turn from the right wall, t = height angle.
static func _on(hall: HallShell.Hall, size: Vector2, round: float, t: float) -> Vector3:
	return Vector3(cos(round) * cos(t) * size.x, hall.height + sin(t) * size.y, -sin(round) * cos(t) * size.x)


static func _out(size: Vector2, round: float, t: float) -> Vector3:
	var flat: float = cos(t) / size.x
	return Vector3(cos(round) * flat, sin(t) / size.y, -sin(round) * flat).normalized()
