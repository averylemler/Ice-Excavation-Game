class_name PropKit
## Placeholder models for things built around camp (lamppost, decor) and the
## props visible upgrades add to the world, built from ShapeKit shapes.
## Origin at the bottom centre, facing +z, metres. build(id) knows every id
## here, in PropKitTown (Bearville and the bear's stand) and PropKitMuseum.
## No game logic. Must NOT know about any feature.

const WOOD: Color = Color(0.5, 0.34, 0.2)
const DARK_WOOD: Color = Color(0.32, 0.21, 0.13)
const IRON: Color = Color(0.18, 0.19, 0.21)
const SNOW: Color = Color(0.96, 0.97, 1.0)
const PINE: Color = Color(0.16, 0.38, 0.27)
const ICE: Color = Color(0.7, 0.88, 1.0)
const WARM: Color = Color(1.0, 0.78, 0.48)


## A new model for prop `id` (an empty Node3D for an unknown id).
static func build(id: StringName) -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = String(id).to_pascal_case()
	match id:
		&"lamppost": lamppost(root)
		&"pine": pine(root)
		&"planter": planter(root)
		&"fountain": fountain(root)
		&"snowman": snowman(root)
		&"bench": bench(root)
		&"bunting": bunting(root, 3.6)
		&"campfire": campfire(root)
		&"sculpture": sculpture(root)
		&"totem": totem(root)
		&"stove": stove(root)
		_:
			if not PropKitTown.build_into(root, id) and not PropKitMuseum.build_into(root, id):
				push_warning("PropKit: no prop '%s'" % id)
	return root


## Iron lamppost with a glowing lantern; the light itself is added by whoever
## shows it (it dims with the time of day). Lantern centre at y = 2.85.
static func lamppost(root: Node3D) -> void:
	var iron: StandardMaterial3D = ShapeKit.mat(IRON, 0.5)
	ShapeKit.cylinder(root, 0.22, 0.28, 0.2, iron, Vector3(0.0, 0.1, 0.0))
	ShapeKit.cylinder(root, 0.05, 0.07, 2.6, iron, Vector3(0.0, 1.4, 0.0))
	ShapeKit.box(root, Vector3(0.34, 0.06, 0.34), iron, Vector3(0.0, 2.68, 0.0))
	ShapeKit.box(root, Vector3(0.26, 0.32, 0.26), ShapeKit.mat(WARM, 0.3, 2.5), Vector3(0.0, 2.85, 0.0))
	ShapeKit.cylinder(root, 0.0, 0.24, 0.18, iron, Vector3(0.0, 3.1, 0.0))


static func pine(root: Node3D) -> void:
	ShapeKit.cylinder(root, 0.12, 0.16, 0.7, ShapeKit.mat(DARK_WOOD), Vector3(0.0, 0.35, 0.0))
	var green: StandardMaterial3D = ShapeKit.mat(PINE)
	var snow: StandardMaterial3D = ShapeKit.mat(SNOW, 0.9)
	for i: int in 3:
		var y: float = 0.7 + i * 0.75
		var r: float = 1.0 - i * 0.26
		ShapeKit.cylinder(root, 0.0, r, 1.2, green, Vector3(0.0, y + 0.5, 0.0))
		ShapeKit.cylinder(root, 0.0, r * 0.55, 0.45, snow, Vector3(0.0, y + 0.95, 0.0))


static func planter(root: Node3D) -> void:
	ShapeKit.box(root, Vector3(1.2, 0.45, 0.5), ShapeKit.mat(WOOD), Vector3(0.0, 0.225, 0.0))
	ShapeKit.box(root, Vector3(1.1, 0.05, 0.42), ShapeKit.mat(SNOW), Vector3(0.0, 0.46, 0.0))
	var petal: StandardMaterial3D = ShapeKit.mat(ICE, 0.15, 0.6)
	var stem: StandardMaterial3D = ShapeKit.mat(Color(0.5, 0.7, 0.75))
	for i: int in 5:
		var x: float = -0.44 + i * 0.22
		var h: float = 0.25 + 0.08 * (i % 2)
		ShapeKit.cylinder(root, 0.012, 0.012, h, stem, Vector3(x, 0.46 + h * 0.5, 0.0))
		ShapeKit.sphere(root, Vector3(0.16, 0.1, 0.16), petal, Vector3(x, 0.48 + h, 0.0))


static func fountain(root: Node3D) -> void:
	var stone: StandardMaterial3D = ShapeKit.mat(Color(0.78, 0.8, 0.84))
	var ice: StandardMaterial3D = ShapeKit.mat(ICE, 0.1, 0.25)
	ShapeKit.cylinder(root, 1.3, 1.4, 0.5, stone, Vector3(0.0, 0.25, 0.0))
	ShapeKit.cylinder(root, 1.15, 1.15, 0.06, ice, Vector3(0.0, 0.5, 0.0))
	ShapeKit.cylinder(root, 0.18, 0.25, 1.3, stone, Vector3(0.0, 1.1, 0.0))
	ShapeKit.cylinder(root, 0.6, 0.3, 0.2, stone, Vector3(0.0, 1.8, 0.0))
	ShapeKit.cylinder(root, 0.02, 0.12, 0.9, ice, Vector3(0.0, 2.35, 0.0))
	for i: int in 6:
		var a: float = TAU * i / 6.0
		ShapeKit.stick(root, Vector3(0.0, 1.9, 0.0), Vector3(cos(a) * 0.95, 0.55, sin(a) * 0.95), 0.04, ice)


static func snowman(root: Node3D) -> void:
	var snow: StandardMaterial3D = ShapeKit.mat(SNOW, 0.95)
	ShapeKit.sphere(root, Vector3.ONE * 0.9, snow, Vector3(0.0, 0.42, 0.0))
	ShapeKit.sphere(root, Vector3.ONE * 0.65, snow, Vector3(0.0, 1.08, 0.0))
	ShapeKit.sphere(root, Vector3.ONE * 0.45, snow, Vector3(0.0, 1.55, 0.0))
	var coal: StandardMaterial3D = ShapeKit.mat(Color(0.08, 0.08, 0.09))
	for x: float in [-0.08, 0.08]:
		ShapeKit.sphere(root, Vector3.ONE * 0.05, coal, Vector3(x, 1.62, 0.2))
	var nose: MeshInstance3D = ShapeKit.cylinder(root, 0.0, 0.04, 0.22, ShapeKit.mat(Color(0.95, 0.5, 0.15)), Vector3(0.0, 1.55, 0.3))
	nose.rotation.x = PI * 0.5
	ShapeKit.cylinder(root, 0.25, 0.27, 0.1, ShapeKit.mat(Color(0.8, 0.15, 0.15)), Vector3(0.0, 1.33, 0.0))
	ShapeKit.cylinder(root, 0.17, 0.17, 0.28, coal, Vector3(0.0, 1.9, 0.0))


static func bench(root: Node3D) -> void:
	var wood: StandardMaterial3D = ShapeKit.mat(WOOD)
	var iron: StandardMaterial3D = ShapeKit.mat(IRON, 0.5)
	ShapeKit.box(root, Vector3(1.6, 0.06, 0.45), wood, Vector3(0.0, 0.45, 0.0))
	ShapeKit.box(root, Vector3(1.6, 0.35, 0.05), wood, Vector3(0.0, 0.72, -0.22))
	for x: float in [-0.7, 0.7]:
		ShapeKit.box(root, Vector3(0.06, 0.45, 0.4), iron, Vector3(x, 0.225, 0.0))


## Two poles with a string of triangle flags `width` m apart.
static func bunting(root: Node3D, width: float) -> void:
	var wood: StandardMaterial3D = ShapeKit.mat(WOOD)
	var half: float = width * 0.5
	for x: float in [-half, half]:
		ShapeKit.cylinder(root, 0.04, 0.05, 2.6, wood, Vector3(x, 1.3, 0.0))
	ShapeKit.stick(root, Vector3(-half, 2.5, 0.0), Vector3(half, 2.5, 0.0), 0.012, ShapeKit.mat(Color(0.3, 0.3, 0.3)))
	var colours: Array[Color] = [Color(0.9, 0.25, 0.25), Color(0.95, 0.8, 0.2), Color(0.25, 0.6, 0.9), Color(0.3, 0.75, 0.4)]
	var n: int = maxi(3, int(width / 0.4))
	for i: int in n:
		var x: float = lerpf(-half + 0.25, half - 0.25, float(i) / float(n - 1))
		var sag: float = 0.25 * (1.0 - pow(x / half, 2.0))
		var flag: MeshInstance3D = ShapeKit.cylinder(root, 0.0, 0.13, 0.3, ShapeKit.mat(colours[i % colours.size()]), Vector3(x, 2.34 - sag, 0.0))
		flag.rotation.z = PI
		flag.scale.z = 0.15


## Ring of stones, logs and a glowing fire (the light is added by its view).
static func campfire(root: Node3D) -> void:
	var stone: StandardMaterial3D = ShapeKit.mat(Color(0.45, 0.45, 0.48))
	for i: int in 9:
		var a: float = TAU * i / 9.0
		ShapeKit.sphere(root, Vector3(0.28, 0.2, 0.24), stone, Vector3(cos(a) * 0.62, 0.08, sin(a) * 0.62))
	var logs: StandardMaterial3D = ShapeKit.mat(DARK_WOOD)
	for i: int in 3:
		var a: float = TAU * i / 3.0
		ShapeKit.stick(root, Vector3(cos(a) * 0.4, 0.05, sin(a) * 0.4), Vector3(0.0, 0.45, 0.0), 0.06, logs)
	ShapeKit.cylinder(root, 0.0, 0.26, 0.55, ShapeKit.mat(Color(1.0, 0.55, 0.15), 0.3, 4.0), Vector3(0.0, 0.35, 0.0))
	ShapeKit.cylinder(root, 0.0, 0.14, 0.45, ShapeKit.mat(Color(1.0, 0.85, 0.3), 0.3, 5.0), Vector3(0.0, 0.42, 0.0))


## A sitting bear carved from ice on a snow block.
static func sculpture(root: Node3D) -> void:
	ShapeKit.box(root, Vector3(1.1, 0.4, 1.1), ShapeKit.mat(SNOW), Vector3(0.0, 0.2, 0.0))
	var ice: StandardMaterial3D = ShapeKit.mat(ICE, 0.05, 0.35)
	ice.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ice.albedo_color.a = 0.75
	ShapeKit.sphere(root, Vector3(0.8, 0.95, 0.7), ice, Vector3(0.0, 0.85, 0.0))
	ShapeKit.sphere(root, Vector3(0.5, 0.45, 0.5), ice, Vector3(0.0, 1.5, 0.08))
	ShapeKit.sphere(root, Vector3(0.22, 0.18, 0.25), ice, Vector3(0.0, 1.45, 0.32))
	for x: float in [-0.18, 0.18]:
		ShapeKit.sphere(root, Vector3.ONE * 0.14, ice, Vector3(x, 1.72, 0.05))


## A totem pole of three painted bear faces.
static func totem(root: Node3D) -> void:
	var colours: Array[Color] = [Color(0.75, 0.3, 0.2), Color(0.2, 0.5, 0.65), Color(0.85, 0.65, 0.2)]
	for i: int in 3:
		var y: float = 0.6 + i * 1.1
		ShapeKit.cylinder(root, 0.4, 0.42, 1.1, ShapeKit.mat(colours[i]), Vector3(0.0, y, 0.0))
		var white: StandardMaterial3D = ShapeKit.mat(SNOW)
		for x: float in [-0.15, 0.15]:
			ShapeKit.sphere(root, Vector3(0.16, 0.16, 0.08), white, Vector3(x, y + 0.2, 0.38))
		ShapeKit.box(root, Vector3(0.3, 0.12, 0.1), ShapeKit.mat(IRON), Vector3(0.0, y - 0.2, 0.4))
	for s: float in [-1.0, 1.0]:
		ShapeKit.box(root, Vector3(0.7, 0.12, 0.3), ShapeKit.mat(colours[0]), Vector3(s * 0.65, 3.2, 0.0))


## A little iron stove with a chimney and a glow (Tent Stove).
static func stove(root: Node3D) -> void:
	var iron: StandardMaterial3D = ShapeKit.mat(IRON, 0.45)
	ShapeKit.box(root, Vector3(0.6, 0.55, 0.5), iron, Vector3(0.0, 0.4, 0.0))
	for x: float in [-0.24, 0.24]:
		ShapeKit.box(root, Vector3(0.06, 0.14, 0.06), iron, Vector3(x, 0.07, 0.0))
	ShapeKit.box(root, Vector3(0.3, 0.18, 0.02), ShapeKit.mat(Color(1.0, 0.5, 0.15), 0.3, 4.0), Vector3(0.0, 0.38, 0.26))
	ShapeKit.cylinder(root, 0.07, 0.07, 1.6, iron, Vector3(0.18, 1.45, -0.1))


## Plank cover over a hole, `size` m square, hinged on its -z edge (the
## planks are under `Lid`, which the view tips up when it is open).
static func hole_cover(root: Node3D, size: float) -> Node3D:
	var lid: Node3D = Node3D.new()
	lid.name = "Lid"
	lid.position = Vector3(0.0, 0.0, -size * 0.5)
	root.add_child(lid)
	var planks: int = 6
	var w: float = size / planks
	for i: int in planks:
		var shade: Color = WOOD.darkened(0.08 * (i % 3))
		ShapeKit.box(lid, Vector3(w - 0.03, 0.08, size), ShapeKit.mat(shade), Vector3(-size * 0.5 + w * (i + 0.5), 0.04, size * 0.5))
	for z: float in [0.25, size - 0.25]:
		ShapeKit.box(lid, Vector3(size, 0.05, 0.14), ShapeKit.mat(DARK_WOOD), Vector3(0.0, 0.1, z))
	ShapeKit.box(lid, Vector3(0.3, 0.05, 0.08), ShapeKit.mat(IRON, 0.4), Vector3(0.0, 0.14, size - 0.12))
	return lid


## A plank bridge `length` m long along +z, `width` m wide, with rope rails.
static func bridge(root: Node3D, length: float, width: float) -> void:
	var half: float = width * 0.5
	var n: int = maxi(1, int(length / 0.3))
	for i: int in n:
		var shade: Color = WOOD.darkened(0.07 * (i % 3))
		ShapeKit.box(root, Vector3(width, 0.08, length / n - 0.03), ShapeKit.mat(shade), Vector3(0.0, -0.04, (i + 0.5) * length / n))
	var beam: StandardMaterial3D = ShapeKit.mat(DARK_WOOD)
	for x: float in [-half + 0.08, half - 0.08]:
		ShapeKit.box(root, Vector3(0.14, 0.16, length), beam, Vector3(x, -0.16, length * 0.5))
	var rope: StandardMaterial3D = ShapeKit.mat(Color(0.75, 0.65, 0.45))
	var posts: int = maxi(2, int(length / 2.0) + 1)
	for s: float in [-half, half]:
		for i: int in posts:
			var z: float = length * i / float(posts - 1)
			ShapeKit.box(root, Vector3(0.08, 1.0, 0.08), beam, Vector3(s, 0.5, z))
		ShapeKit.stick(root, Vector3(s, 0.95, 0.0), Vector3(s, 0.95, length), 0.025, rope)
