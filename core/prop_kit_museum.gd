class_name PropKitMuseum
## Props that visible upgrades add to the owl's museum (the owl's desk,
## velvet ropes, spotlights, a ticket booth, a gift shop, a penguin guide,
## bookshelves, a skylight, banners and a red carpet). Part of PropKit:
## origin at the bottom centre, facing +z, metres.
## No game logic. Must NOT know about any feature.

const RED: Color = Color(0.7, 0.1, 0.14)
const BRASS: Color = Color(0.85, 0.68, 0.3)


## Builds prop `id` into `root`. False if the id is not a museum prop.
static func build_into(root: Node3D, id: StringName) -> bool:
	match id:
		&"owl_desk": owl_desk(root)
		&"velvet_ropes": velvet_ropes(root, 10.0)
		&"spotlights": spotlights(root)
		&"ticket_booth": ticket_booth(root)
		&"gift_shop": gift_shop(root)
		&"penguin_guide": penguin_guide(root)
		&"bookshelves": bookshelves(root)
		&"skylight": skylight(root)
		&"banners": banners(root)
		&"red_carpet": red_carpet(root, 12.0)
		_: return false
	return true


## A desk with a ledger and a magnifying glass (Owl's Appraisal).
static func owl_desk(root: Node3D) -> void:
	var wood: StandardMaterial3D = ShapeKit.mat(PropKit.DARK_WOOD)
	ShapeKit.box(root, Vector3(1.4, 0.06, 0.7), wood, Vector3(0.0, 0.8, 0.0))
	ShapeKit.box(root, Vector3(1.4, 0.77, 0.06), wood, Vector3(0.0, 0.385, 0.32))
	for x: float in [-0.66, 0.66]:
		ShapeKit.box(root, Vector3(0.06, 0.77, 0.66), wood, Vector3(x, 0.385, 0.0))
	ShapeKit.box(root, Vector3(0.4, 0.04, 0.3), ShapeKit.mat(Color(0.95, 0.92, 0.82)), Vector3(-0.2, 0.85, 0.0))
	ShapeKit.box(root, Vector3(0.42, 0.05, 0.32), ShapeKit.mat(RED), Vector3(-0.2, 0.825, 0.0))
	var lens: MeshInstance3D = ShapeKit.cylinder(root, 0.09, 0.09, 0.02, ShapeKit.mat(Color(0.75, 0.9, 1.0), 0.05, 0.3), Vector3(0.35, 0.86, 0.0))
	lens.rotation.z = 0.2
	ShapeKit.stick(root, Vector3(0.43, 0.85, 0.0), Vector3(0.62, 0.84, 0.05), 0.015, ShapeKit.mat(BRASS, 0.3))


## A line of brass posts with a red rope, `length` m along +z.
static func velvet_ropes(root: Node3D, length: float) -> void:
	var brass: StandardMaterial3D = ShapeKit.mat(BRASS, 0.3)
	var rope: StandardMaterial3D = ShapeKit.mat(RED, 0.9)
	var n: int = maxi(2, int(length / 1.6) + 1)
	for i: int in n:
		var z: float = length * i / float(n - 1)
		ShapeKit.cylinder(root, 0.16, 0.18, 0.04, brass, Vector3(0.0, 0.02, z))
		ShapeKit.cylinder(root, 0.03, 0.03, 0.9, brass, Vector3(0.0, 0.45, z))
		ShapeKit.sphere(root, Vector3.ONE * 0.08, brass, Vector3(0.0, 0.92, z))
		if i < n - 1:
			ShapeKit.stick(root, Vector3(0.0, 0.85, z), Vector3(0.0, 0.85, length * (i + 1) / float(n - 1)), 0.025, rope)


## A row of spotlights that glow (Gallery Lights), on long rods: the museum's
## vaulted ceiling is high.
static func spotlights(root: Node3D) -> void:
	var iron: StandardMaterial3D = ShapeKit.mat(PropKit.IRON, 0.4)
	var glow: StandardMaterial3D = ShapeKit.mat(PropKit.WARM, 0.3, 4.0)
	var drop: float = 5.4
	for i: int in 5:
		var z: float = -i * 3.0
		ShapeKit.stick(root, Vector3(0.0, 0.0, z), Vector3(0.0, -drop, z), 0.02, iron)
		ShapeKit.cylinder(root, 0.12, 0.22, 0.25, iron, Vector3(0.0, -drop - 0.12, z))
		ShapeKit.cylinder(root, 0.2, 0.2, 0.02, glow, Vector3(0.0, -drop - 0.25, z))


static func ticket_booth(root: Node3D) -> void:
	var wood: StandardMaterial3D = ShapeKit.mat(Color(0.9, 0.88, 0.82))
	ShapeKit.box(root, Vector3(1.4, 1.1, 1.2), wood, Vector3(0.0, 0.55, 0.0))
	for x: float in [-0.65, 0.65]:
		ShapeKit.box(root, Vector3(0.1, 1.1, 1.2), wood, Vector3(x, 1.65, 0.0))
	ShapeKit.box(root, Vector3(1.6, 0.2, 1.4), ShapeKit.mat(RED), Vector3(0.0, 2.3, 0.0))
	ShapeKit.box(root, Vector3(1.2, 0.05, 0.4), ShapeKit.mat(PropKit.DARK_WOOD), Vector3(0.0, 1.12, 0.6))
	ShapeKit.label(root, "TICKETS", 48, Vector3(0.0, 2.3, 0.72), 0.004)


static func gift_shop(root: Node3D) -> void:
	var wood: StandardMaterial3D = ShapeKit.mat(PropKit.WOOD)
	ShapeKit.box(root, Vector3(2.2, 0.9, 0.7), wood, Vector3(0.0, 0.45, 0.0))
	ShapeKit.box(root, Vector3(2.2, 1.8, 0.2), wood, Vector3(0.0, 1.8, -0.3))
	var colours: Array[Color] = [Color(0.9, 0.3, 0.3), Color(0.3, 0.6, 0.9), Color(0.95, 0.8, 0.3), Color(0.5, 0.8, 0.5)]
	for i: int in 8:
		var at: Vector3 = Vector3(-0.85 + (i % 4) * 0.56, 1.3 + (i / 4) * 0.6, -0.12)
		ShapeKit.box(root, Vector3(0.3, 0.3, 0.2), ShapeKit.mat(colours[i % 4]), at)
	for i: int in 4:
		ShapeKit.sphere(root, Vector3(0.22, 0.3, 0.2), ShapeKit.mat(Color(0.97, 0.97, 0.97)), Vector3(-0.75 + i * 0.5, 1.05, 0.0))
	ShapeKit.label(root, "GIFT SHOP", 48, Vector3(0.0, 2.55, -0.18), 0.004)


## A little penguin in a bow tie, holding a flag (Penguin Tour Guide).
static func penguin_guide(root: Node3D) -> void:
	var black: StandardMaterial3D = ShapeKit.mat(Color(0.08, 0.09, 0.12))
	ShapeKit.sphere(root, Vector3(0.55, 0.85, 0.5), black, Vector3(0.0, 0.48, 0.0))
	ShapeKit.sphere(root, Vector3(0.42, 0.65, 0.2), ShapeKit.mat(PropKit.SNOW), Vector3(0.0, 0.45, 0.17))
	ShapeKit.sphere(root, Vector3.ONE * 0.36, black, Vector3(0.0, 1.0, 0.0))
	var orange: StandardMaterial3D = ShapeKit.mat(Color(0.98, 0.6, 0.15))
	var beak: MeshInstance3D = ShapeKit.cylinder(root, 0.0, 0.05, 0.14, orange, Vector3(0.0, 0.98, 0.22))
	beak.rotation.x = PI * 0.5
	for x: float in [-0.1, 0.1]:
		ShapeKit.box(root, Vector3(0.12, 0.04, 0.18), orange, Vector3(x, 0.02, 0.06))
	ShapeKit.box(root, Vector3(0.18, 0.06, 0.04), ShapeKit.mat(RED), Vector3(0.0, 0.82, 0.2))
	ShapeKit.stick(root, Vector3(0.3, 0.4, 0.05), Vector3(0.3, 1.6, 0.05), 0.012, ShapeKit.mat(PropKit.IRON))
	ShapeKit.box(root, Vector3(0.35, 0.22, 0.02), ShapeKit.mat(Color(0.25, 0.55, 0.9)), Vector3(0.48, 1.48, 0.05))


static func bookshelves(root: Node3D) -> void:
	var wood: StandardMaterial3D = ShapeKit.mat(PropKit.DARK_WOOD)
	var colours: Array[Color] = [Color(0.6, 0.15, 0.15), Color(0.15, 0.3, 0.55), Color(0.2, 0.45, 0.25), Color(0.7, 0.55, 0.2)]
	for s: int in 2:
		var x: float = -0.9 + s * 1.8
		ShapeKit.box(root, Vector3(1.6, 2.4, 0.4), wood, Vector3(x, 1.2, -0.05))
		for row: int in 4:
			for b: int in 9:
				var h: float = 0.32 + 0.06 * ((b * 7 + row) % 3)
				ShapeKit.box(root, Vector3(0.14, h, 0.28), ShapeKit.mat(colours[(b + row) % 4]),
						Vector3(x - 0.64 + b * 0.16, 0.2 + row * 0.56 + h * 0.5, 0.05))


## A glowing glass skylight panel, 6 x 6 m, to hang under a ceiling.
static func skylight(root: Node3D) -> void:
	var frame: StandardMaterial3D = ShapeKit.mat(Color(0.3, 0.32, 0.36), 0.4)
	ShapeKit.box(root, Vector3(6.0, 0.06, 6.0), ShapeKit.mat(Color(0.75, 0.9, 1.0), 0.05, 1.6), Vector3(0.0, 0.0, 0.0))
	for i: int in 4:
		var t: float = -3.0 + i * 2.0
		ShapeKit.box(root, Vector3(6.1, 0.1, 0.12), frame, Vector3(0.0, -0.04, t))
		ShapeKit.box(root, Vector3(0.12, 0.1, 6.1), frame, Vector3(t, -0.04, 0.0))


## Two tall hanging banners either side of the museum's door (Grand Opening).
static func banners(root: Node3D) -> void:
	for x: float in [-3.4, 3.4]:
		ShapeKit.box(root, Vector3(0.9, 0.06, 0.06), ShapeKit.mat(BRASS, 0.3), Vector3(x, 0.0, 0.0))
		ShapeKit.box(root, Vector3(0.8, 2.4, 0.03), ShapeKit.mat(RED), Vector3(x, -1.2, 0.0))
		ShapeKit.box(root, Vector3(0.5, 0.5, 0.01), ShapeKit.mat(BRASS, 0.3, 0.4), Vector3(x, -1.0, 0.02))


## A red carpet `length` m along +z.
static func red_carpet(root: Node3D, length: float) -> void:
	ShapeKit.box(root, Vector3(1.4, 0.02, length), ShapeKit.mat(RED, 0.95), Vector3(0.0, 0.01, length * 0.5))
	for x: float in [-0.66, 0.66]:
		ShapeKit.box(root, Vector3(0.06, 0.025, length), ShapeKit.mat(BRASS, 0.4), Vector3(x, 0.012, length * 0.5))
