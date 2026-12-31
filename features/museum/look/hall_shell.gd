class_name HallShell
## One vaulted ice hall of the museum: side walls with a tall arched window in
## every bay, pilasters and cornices, a high coffered barrel vault on ribs,
## and outside the curved roof, buttresses and spires. The main hall and the
## giant finds hall are both made here, so they grow bay by bay with the
## collection. The round ends (HallEnd) use its walls too. Pure builder: adds triangles to ArchedWall.Sheets.

## How thick the roof is over the vault (m).
const ROOF: float = 0.45
const VAULT_STEPS: int = 28

## A hall's size and windows (museum space: it runs from z = -start back).
class Hall:
	var start: float = 0.0
	var length: float = 10.0
	var width: float = 14.0
	var height: float = 7.0  # where the walls end and the vault starts
	var rise: float = 5.0  # from there to the crown of the vault
	var thickness: float = 0.6
	var bay: float = 4.6  # wished for; the real one divides the length evenly
	var window_half: float = 1.0
	var window_sill: float = 2.3
	var window_spring: float = 5.0
	## Half width of the archway to the entrance in the middle of the pit side
	## (0 = no archway), and where its arch starts. Such a hall has an odd
	## number of bays, so the archway is in the middle of one.
	var door_half: float = 0.0
	var door_spring: float = 3.0

	## How many bays (one window each side per bay) and how long each is.
	func bays() -> int:
		if door_half > 0.0:
			return maxi(roundi((length / maxf(bay, 1.0) - 1.0) * 0.5), 1) * 2 + 1
		return maxi(roundi(length / maxf(bay, 1.0)), 1)

	## How many bays bay `i` is from the archway's (99 = there is none here).
	func from_door(i: int, side: float) -> int:
		return absi(i - bays() / 2) if door_half > 0.0 and side < 0.0 else 99

	func bay_length() -> float:
		return length / bays()

	## Height of the vault's underside at `x`, and of the roof over it.
	func vault_y(x: float) -> float:
		var a: float = width * 0.5
		return height + rise * sqrt(maxf(1.0 - x * x / (a * a), 0.0))

	func roof_y(x: float) -> float:
		var a: float = width * 0.5 + thickness
		return height + (rise + ROOF) * sqrt(maxf(1.0 - x * x / (a * a), 0.0))


## Builds the hall's two side walls, vault, roof and trim.
static func build(sheets: ArchedWall.Sheets, hall: Hall) -> void:
	for side: float in [-1.0, 1.0]:
		side_wall(sheets, hall, side)
	_vault(sheets, hall)
	for i: int in hall.bays() + 1:
		var z: float = -hall.start - i * hall.bay_length()
		var middle: bool = i > 0 and i < hall.bays()
		_rib(sheets.trim, hall, z)
		for side: float in [-1.0, 1.0]:
			var at_door: bool = hall.from_door(i, side) == 0 or hall.from_door(i - 1, side) == 0
			pier(sheets.trim, hall, side, z, middle and not at_door)


## One long wall of the hall (side -1 or 1) with its windows and mouldings.
static func side_wall(sheets: ArchedWall.Sheets, hall: Hall, side: float) -> void:
	var xf: Transform3D = Transform3D(Basis(Vector3.UP, PI * 0.5 * side),
			Vector3(side * (hall.width * 0.5 + hall.thickness), 0.0, -hall.start))
	var wall: ArchedWall = ArchedWall.new(sheets, xf, hall.thickness)
	for i: int in hall.bays():
		var x: float = side * (i + 0.5) * hall.bay_length()
		if hall.from_door(i, side) == 0:
			wall.open(x, hall.door_half, 0.0, hall.door_spring)
		elif hall.from_door(i, side) > 1:  # the entrance stands in front of the bays next to it
			wall.open(x, hall.window_half, hall.window_sill, hall.window_spring)
	wall.build(minf(side * hall.length, 0.0), maxf(side * hall.length, 0.0), func(_x: float) -> float: return hall.height)
	for i: int in wall.openings.size():
		var doorway: bool = is_zero_approx(wall.openings[i]["sill"] as float)
		wall.trim(i, 0.4 if doorway else 0.24, 0.14 if doorway else 0.09)
		if not doorway:
			wall.window(i)
	var gap: float = hall.door_half if side < 0.0 else 0.0
	if gap > 0.0:
		var part: float = hall.length * 0.5 - gap - 0.4
		_mouldings(sheets.trim, hall, side, hall.start + part * 0.5, part)
		_mouldings(sheets.trim, hall, side, hall.start + hall.length - part * 0.5, part)
	else:
		_mouldings(sheets.trim, hall, side, hall.start + hall.length * 0.5, hall.length)
	# The cornice under the vault, and the eaves outside.
	var inside: float = side * hall.width * 0.5
	var z: float = -hall.start - hall.length * 0.5
	sheets.trim.paint(ArchedWall.TRIM)
	sheets.trim.box(Vector3(0.24, 0.18, hall.length), Vector3(inside - side * 0.12, hall.height - 0.32, z))
	sheets.trim.box(Vector3(0.40, 0.16, hall.length), Vector3(inside - side * 0.2, hall.height - 0.14, z))
	sheets.trim.box(Vector3(0.36, 0.3, hall.length), Vector3(inside + side * (hall.thickness + 0.18), hall.height - 0.1, z))


# Skirting inside and the plinth outside, `long` metres of it round `middle`.
static func _mouldings(ice: HallMesh, hall: Hall, side: float, middle: float, long: float) -> void:
	var inside: float = side * hall.width * 0.5
	ice.paint(ArchedWall.DEEP)
	ice.box(Vector3(0.12, 0.45, long), Vector3(inside - side * 0.06, 0.225, -middle))
	ice.paint(ArchedWall.TRIM)
	ice.box(Vector3(0.24, 0.5, long), Vector3(inside + side * (hall.thickness + 0.12), 0.05, -middle))


# The barrel vault seen from inside, and the roof over it.
static func _vault(sheets: ArchedWall.Sheets, hall: Hall) -> void:
	var a: float = hall.width * 0.5
	var z0: float = -hall.start
	var step: float = hall.bay_length()
	for i: int in VAULT_STEPS:
		var t0: float = PI * i / VAULT_STEPS
		var t1: float = PI * (i + 1) / VAULT_STEPS
		for bay: int in hall.bays():
			var za: float = z0 - bay * step
			for inner: bool in [true, false]:
				var size: Vector2 = Vector2(a, hall.rise) if inner else Vector2(a + hall.thickness, hall.rise + ROOF)
				var ice: HallMesh = sheets.trim if inner else sheets.ice
				ice.paint(ArchedWall.WALL if inner else ArchedWall.TRIM)
				var way: float = -1.0 if inner else 1.0
				ice.smooth_quad(_on(hall, size, t0, za), _on(hall, size, t1, za), _on(hall, size, t1, za - step),
						_on(hall, size, t0, za - step), _out(size, t0) * way, _out(size, t1) * way,
						_out(size, t1) * way, _out(size, t0) * way)
	# Bars along the hall: with the ribs they make the coffers.
	var bars: HallMesh = sheets.trim
	bars.paint(ArchedWall.TRIM)
	for k: int in range(1, 8):
		var t: float = PI * k / 8.0
		var size: Vector2 = Vector2(a, hall.rise)
		var up: Vector3 = _out(size, t)
		bars.place = Transform3D(Basis(up.cross(Vector3.BACK), up, Vector3.BACK), _on(hall, size, t, z0 - hall.length * 0.5))
		bars.box(Vector3(0.34 if k == 4 else 0.2, 0.26, hall.length), Vector3.ZERO)
	bars.place = Transform3D.IDENTITY


# At the end of a bay: the rib across the vault, and the one over the roof.
static func _rib(ice: HallMesh, hall: Hall, z: float) -> void:
	var a: float = hall.width * 0.5
	var line: PackedVector2Array = PackedVector2Array()
	var over: PackedVector2Array = PackedVector2Array()
	for i: int in VAULT_STEPS + 1:
		var t: float = PI - PI * i / VAULT_STEPS
		line.append(Vector2(cos(t) * a, hall.height + sin(t) * hall.rise))
		over.append(Vector2(cos(t) * (a + hall.thickness), hall.height + sin(t) * (hall.rise + ROOF)))
	ice.paint(ArchedWall.TRIM)
	ice.band(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, z - 0.22)), line, 0.44, 0.44)
	ice.band(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, z - 0.15)), over, 0.3, 0.3)


## The pilaster a rib stands on and, if `outside`, the buttress and spire
## behind it on the other side of the wall.
static func pier(ice: HallMesh, hall: Hall, side: float, z: float, outside: bool) -> void:
	var a: float = hall.width * 0.5
	var x: float = side * a
	var h: float = hall.height
	ice.paint(ArchedWall.TRIM)
	ice.box(Vector3(0.2, h, 0.7), Vector3(x - side * 0.1, h * 0.5, z))
	ice.box(Vector3(0.36, 0.5, 0.86), Vector3(x - side * 0.18, 0.25, z))
	ice.lathe(PackedVector2Array([Vector2(0.27, 0.5), Vector2(0.27, 0.6), Vector2(0.2, 0.7), Vector2(0.17, h - 1.0),
			Vector2(0.21, h - 0.95), Vector2(0.19, h - 0.88), Vector2(0.3, h - 0.55), Vector2(0.3, h - 0.42)]),
			Vector3(x - side * 0.2, 0.0, z), 14)
	if not outside:
		return
	var out: float = side * (a + hall.thickness)
	ice.taper_box(Vector3(0.7, h * 0.5, 0.8), Vector2(0.7, 0.8), Vector3(out + side * 0.35, h * 0.25 - 0.3, z))
	ice.taper_box(Vector3(0.7, 0.5, 0.8), Vector2(0.3, 0.7), Vector3(out + side * 0.35, h * 0.5 - 0.05, z))
	ice.box(Vector3(0.4, h * 0.5, 0.7), Vector3(out + side * 0.2, h * 0.75 - 0.1, z))
	spire(ice, Vector3(out + side * 0.2, h, z), 0.5, 1.7)


## A square ice pinnacle, `height` tall and `wide` across, standing at `foot`.
static func spire(ice: HallMesh, foot: Vector3, wide: float, height: float) -> void:
	ice.box(Vector3(wide, height * 0.35, wide), foot + Vector3.UP * height * 0.175)
	ice.box(Vector3(wide * 1.3, 0.1, wide * 1.3), foot + Vector3.UP * height * 0.37)
	ice.taper_box(Vector3(wide * 0.95, height * 0.6, wide * 0.95), Vector2.ZERO, foot + Vector3.UP * height * 0.7)


# A point of the ellipse `size` over the hall at angle t, and the way out there.
static func _on(hall: Hall, size: Vector2, t: float, z: float) -> Vector3:
	return Vector3(cos(t) * size.x, hall.height + sin(t) * size.y, z)


static func _out(size: Vector2, t: float) -> Vector3:
	return Vector3(cos(t) / size.x, sin(t) / size.y, 0.0).normalized()
