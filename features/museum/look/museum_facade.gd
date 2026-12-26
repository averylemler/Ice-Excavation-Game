class_name MuseumFacade
## The museum's grand front, like a European palace cut out of ice: a portico
## of four fluted columns with a pediment and the owl's medallion, the arched
## doorway, arched windows on both wings, a half-round fan window high over
## the door, and a turret with a spire at each corner.
## Pure builder: adds triangles to ArchedWall.Sheets and the sign under `parent`.

## How far the portico's columns stand in front of the wall (m).
const PORTICO: float = 1.15
const COLUMN_X: PackedFloat32Array = [2.45, 4.6]
const COLUMN_HEIGHT: float = 6.0


## Builds the front of `hall` (its front wall at z = 0) with a door of
## `door` (width, height at the top of its arch).
static func build(parent: Node3D, sheets: ArchedWall.Sheets, hall: HallShell.Hall, door: Vector2) -> void:
	var ice: HallMesh = sheets.ice
	var edge: float = hall.width * 0.5 + hall.thickness
	var wall: ArchedWall = ArchedWall.new(sheets, Transform3D.IDENTITY, hall.thickness)
	wall.open(0.0, door.x * 0.5, 0.0, door.y - door.x * 0.5)
	var crown: float = hall.height + hall.rise
	var fan: float = minf(2.1, (crown - 8.9) * 0.8)
	if fan > 0.5:
		wall.open(0.0, fan, crown - 0.75 - fan, crown - 0.75 - fan)
	for x: float in wing_windows(hall):
		wall.open(-x, hall.window_half * 0.9, hall.window_sill + 0.3, hall.window_spring)
		wall.open(x, hall.window_half * 0.9, hall.window_sill + 0.3, hall.window_spring)
	wall.build(-edge, edge, hall.roof_y, true)
	wall.trim(0, 0.34, 0.14)
	for i: int in range(1, wall.openings.size()):
		wall.trim(i, 0.24, 0.1)
		wall.window(i)
	_portico(ice)
	_coping(ice, hall)
	for side: float in [-1.0, 1.0]:
		_turret(ice, Vector3(side * (edge + 0.1), -0.3, -0.1), hall.height + 1.6)
	ice.paint(ArchedWall.TRIM)
	ice.box(Vector3(edge * 2.0, 0.4, PORTICO + 0.55), Vector3(0.0, -0.21, (PORTICO + 0.55) * 0.5))  # the terrace
	ice.box(Vector3(edge * 2.0, 0.3, 0.3), Vector3(0.0, hall.height - 0.1, 0.12))
	_owl_medallion(parent, ice, Vector3(0.0, COLUMN_HEIGHT + 1.75, PORTICO + 0.5))
	var sign: MeshInstance3D = ShapeKit.box(parent, Vector3(5.4, 0.44, 0.06), ShapeKit.mat(Color(0.07, 0.2, 0.36), 0.25),
			Vector3(0.0, COLUMN_HEIGHT + 0.41, PORTICO + 0.42))
	ShapeKit.board_label(parent, sign, "OWL MUSEUM OF THE ICE", 84, 0.0042)


## Where the windows of one wing stand (x from the middle), as many as fit
## between the portico and the corner.
static func wing_windows(hall: HallShell.Hall) -> PackedFloat32Array:
	var from: float = COLUMN_X[1] + 0.5
	var to: float = hall.width * 0.5 - 0.3
	var need: float = hall.window_half * 0.9 * 2.0 + 0.7
	var count: int = floori((to - from) / need)
	var out: PackedFloat32Array = PackedFloat32Array()
	for i: int in count:
		out.append(from + (to - from) * (i + 0.5) / count)
	return out


static func _portico(ice: HallMesh) -> void:
	var h: float = COLUMN_HEIGHT
	var wide: float = COLUMN_X[1] * 2.0 + 1.0
	for x: float in COLUMN_X:
		for side: float in [-1.0, 1.0]:
			column(ice, Vector3(side * x, 0.0, PORTICO), 0.3, h)
			ice.box(Vector3(0.62, h, 0.16), Vector3(side * x, h * 0.5, 0.08))  # its echo on the wall
	ice.paint(ArchedWall.TRIM)
	var deep: float = PORTICO + 0.42
	ice.box(Vector3(wide, 0.28, deep), Vector3(0.0, h + 0.14, deep * 0.5))
	ice.box(Vector3(wide - 0.12, 0.5, deep - 0.06), Vector3(0.0, h + 0.5, (deep - 0.06) * 0.5))
	ice.box(Vector3(wide + 0.4, 0.2, deep + 0.2), Vector3(0.0, h + 0.85, (deep + 0.2) * 0.5))
	var teeth: int = roundi(wide / 0.42)
	for i: int in teeth:
		ice.box(Vector3(0.2, 0.1, 0.14), Vector3((i + 0.5 - teeth * 0.5) * wide / teeth, h + 0.71, deep - 0.01))
	# The pediment: a triangle set back behind its sloping cornices.
	var base: float = h + 0.95
	var half: float = wide * 0.5 + 0.2
	var top: float = 1.75
	ice.paint(ArchedWall.WALL)
	ice.triangle(Vector3(-half, base, deep - 0.1), Vector3(half, base, deep - 0.1), Vector3(0.0, base + top, deep - 0.1), Vector3.BACK)
	ice.paint(ArchedWall.TRIM)
	ice.band(Transform3D.IDENTITY, PackedVector2Array([Vector2(-half, base + 0.1), Vector2(0.0, base + top), Vector2(half, base + 0.1)]), 0.26, deep + 0.22)
	HallShell.spire(ice, Vector3(0.0, base + top, deep), 0.3, 1.0)


## A fluted ice column on a base, with a flared, leafy capital.
static func column(ice: HallMesh, foot: Vector3, radius: float, height: float) -> void:
	var r: float = radius
	ice.paint(ArchedWall.TRIM)
	ice.box(Vector3(r * 2.9, 0.16, r * 2.9), foot + Vector3.UP * 0.08)
	ice.lathe(PackedVector2Array([Vector2(r * 1.4, 0.16), Vector2(r * 1.45, 0.24), Vector2(r * 1.35, 0.32), Vector2(r * 1.12, 0.36),
			Vector2(r * 1.2, 0.44), Vector2(r * 1.02, 0.5)]), foot, 24)
	ice.lathe(PackedVector2Array([Vector2(r, 0.5), Vector2(r * 0.98, height * 0.4), Vector2(r * 0.84, height - 0.75)]), foot, 32, 0.09)
	ice.lathe(PackedVector2Array([Vector2(r * 0.98, height - 0.75), Vector2(r, height - 0.68), Vector2(r * 0.86, height - 0.64),
			Vector2(r * 0.95, height - 0.4), Vector2(r * 1.4, height - 0.14)]), foot, 24)
	for ring: int in 2:
		for i: int in 8:  # frost leaves
			var a: float = TAU * (i + ring * 0.5) / 8.0
			var at: Vector3 = Vector3(sin(a), 0.0, cos(a)) * r * (1.12 + ring * 0.22)
			ice.crystal(foot + at + Vector3.UP * (height - 0.3 + ring * 0.16), 0.34, 0.075)
	ice.box(Vector3(r * 3.1, 0.14, r * 3.1), foot + Vector3.UP * (height - 0.07))


# A moulding along the curved top of the front wall, with crystals on it.
static func _coping(ice: HallMesh, hall: HallShell.Hall) -> void:
	var line: PackedVector2Array = PackedVector2Array()
	var edge: float = hall.width * 0.5 + hall.thickness
	for i: int in 33:
		var x: float = -cos(PI * i / 32.0) * edge
		line.append(Vector2(x, hall.roof_y(x) + 0.05))
	ice.paint(ArchedWall.TRIM)
	ice.band(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, -hall.thickness - 0.05)), line, 0.4, hall.thickness + 0.3)
	for i: int in range(-3, 4):
		var x: float = i * edge / 4.2
		HallShell.spire(ice, Vector3(x, hall.roof_y(x) + 0.1, -hall.thickness * 0.5), 0.34 if i != 0 else 0.5, 1.3 if i != 0 else 2.2)


static func _turret(ice: HallMesh, foot: Vector3, height: float) -> void:
	var r: float = 0.95
	ice.paint(ArchedWall.WALL, HallMesh.BLOCKS)
	ice.lathe(PackedVector2Array([Vector2(r, 0.0), Vector2(r, height)]), foot, 8)
	ice.paint(ArchedWall.TRIM)
	ice.lathe(PackedVector2Array([Vector2(r + 0.18, 0.0), Vector2(r + 0.18, 0.7), Vector2(r, 0.85)]), foot, 8)
	for y: float in [height * 0.55, height]:
		ice.lathe(PackedVector2Array([Vector2(r, y - 0.35), Vector2(r + 0.24, y - 0.1), Vector2(r + 0.24, y + 0.08), Vector2(r - 0.1, y + 0.14)]), foot, 8)
	ice.paint(ArchedWall.DEEP)
	ice.lathe(PackedVector2Array([Vector2(r + 0.1, height + 0.1), Vector2(r * 0.5, height + 1.6), Vector2(0.0, height + 4.0)]), foot, 8)
	ice.paint(ArchedWall.TRIM)
	ice.crystal(foot + Vector3.UP * (height + 4.7), 1.0, 0.14, 0.6)


# The owl's face in a ring, in the middle of the pediment.
static func _owl_medallion(parent: Node3D, ice: HallMesh, at: Vector3) -> void:
	ice.paint(ArchedWall.TRIM)
	ice.band(Transform3D(Basis.IDENTITY, at - Vector3(0.0, 0.0, 0.12)), HallMesh.ring_line(Vector2.ZERO, 0.55, 24), 0.12, 0.14, true)
	var white: Material = ShapeKit.mat(Color(0.93, 0.97, 1.0), 0.35)
	var dark: Material = ShapeKit.mat(Color(0.07, 0.2, 0.36), 0.2)
	ShapeKit.sphere(parent, Vector3(0.74, 0.72, 0.2), white, at - Vector3(0.0, 0.04, 0.02))
	for s: float in [-1.0, 1.0]:
		var ear: MeshInstance3D = ShapeKit.cylinder(parent, 0.0, 0.1, 0.24, white, at + Vector3(s * 0.25, 0.32, -0.02))
		ear.rotation.z = -s * 0.4
		ShapeKit.sphere(parent, Vector3(0.24, 0.24, 0.1), dark, at + Vector3(s * 0.16, 0.05, 0.06))
		ShapeKit.sphere(parent, Vector3(0.08, 0.08, 0.05), white, at + Vector3(s * 0.14, 0.09, 0.1))
	var beak: MeshInstance3D = ShapeKit.cylinder(parent, 0.0, 0.055, 0.15, dark, at + Vector3(0.0, -0.12, 0.08))
	beak.rotation.x = PI
