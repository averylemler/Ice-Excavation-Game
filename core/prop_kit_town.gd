class_name PropKitTown
## Props that visible upgrades add to Bearville and the polar bear's ice
## stand (posters, market stalls, sleds, a bell tower, scales, an awning...).
## Part of PropKit: origin at the bottom centre, facing +z, metres.
## No game logic. Must NOT know about any feature.

const W: Color = PropKit.WOOD
const D: Color = PropKit.DARK_WOOD
const RED: Color = Color(0.82, 0.22, 0.2)
const GOLD: Color = Color(0.95, 0.75, 0.25)
const BLUE: Color = Color(0.25, 0.5, 0.8)


## Builds prop `id` into `root`. False if the id is not a town prop.
static func build_into(root: Node3D, id: StringName) -> bool:
	match id:
		&"bear_poster": bear_poster(root)
		&"fish_stall": stall(root, Color(0.3, 0.55, 0.8), "FISH", Color(0.75, 0.8, 0.85))
		&"bakery": stall(root, Color(0.9, 0.6, 0.25), "HONEY BUNS", Color(0.85, 0.6, 0.3))
		&"sleds": sleds(root)
		&"quarry_cart": quarry_cart(root)
		&"plough": plough(root)
		&"ice_rink": ice_rink(root)
		&"bell_tower": bell_tower(root)
		&"festival_tree": festival_tree(root)
		&"brass_scales": brass_scales(root)
		&"awning": awning(root)
		&"auction_bell": auction_bell(root)
		&"export_crates": export_crates(root)
		&"caravan": caravan(root)
		&"golden_counter": golden_counter(root)
		&"licence_plaque": licence_plaque(root)
		&"stand_lanterns": stand_lanterns(root)
		&"stand_flags": stand_flags(root)
		&"gold_sign": gold_sign(root)
		_: return false
	return true


## One "BEARS WANTED" poster in a wooden frame, to hang on a wall or a post
## (Recruiting Posters). Origin at its middle, back at z = 0.
static func bear_poster(root: Node3D) -> void:
	ShapeKit.box(root, Vector3(0.62, 0.86, 0.04), ShapeKit.mat(D), Vector3(0.0, 0.0, 0.02))
	ShapeKit.box(root, Vector3(0.54, 0.78, 0.02), ShapeKit.mat(Color(0.95, 0.88, 0.7)), Vector3(0.0, 0.0, 0.04))
	var fur: StandardMaterial3D = ShapeKit.mat(Color(0.98, 0.98, 0.97))
	var dark: StandardMaterial3D = ShapeKit.mat(Color(0.08, 0.08, 0.1))
	ShapeKit.box(root, Vector3(0.4, 0.3, 0.005), ShapeKit.mat(BLUE), Vector3(0.0, 0.03, 0.052))
	for x: float in [-0.09, 0.09]:
		ShapeKit.sphere(root, Vector3(0.08, 0.08, 0.02), fur, Vector3(x, 0.12, 0.055))
	ShapeKit.sphere(root, Vector3(0.24, 0.22, 0.03), fur, Vector3(0.0, 0.03, 0.058))
	for x: float in [-0.05, 0.05]:
		ShapeKit.sphere(root, Vector3(0.025, 0.025, 0.01), dark, Vector3(x, 0.06, 0.073))
	ShapeKit.sphere(root, Vector3(0.05, 0.035, 0.012), dark, Vector3(0.0, 0.0, 0.074))
	for line: Array in [["BEARS", 0.28], ["WANTED", -0.24]]:
		var text: Label3D = ShapeKit.label(root, line[0] as String, 40, Vector3(0.0, line[1] as float, 0.056), 0.0028)
		text.modulate = Color(0.35, 0.12, 0.08)
		text.outline_size = 0


## A market stall with a striped roof and a sign.
static func stall(root: Node3D, roof: Color, title: String, goods: Color) -> void:
	var wood: StandardMaterial3D = ShapeKit.mat(W)
	ShapeKit.box(root, Vector3(2.0, 0.9, 0.8), wood, Vector3(0.0, 0.45, 0.0))
	for x: float in [-0.95, 0.95]:
		for z: float in [-0.35, 0.35]:
			ShapeKit.box(root, Vector3(0.08, 2.2, 0.08), wood, Vector3(x, 1.1, z))
	for i: int in 5:
		var c: Color = roof if i % 2 == 0 else Color(0.96, 0.96, 0.95)
		var stripe: MeshInstance3D = ShapeKit.box(root, Vector3(0.42, 0.05, 1.1), ShapeKit.mat(c), Vector3(-0.84 + i * 0.42, 2.25, 0.05))
		stripe.rotation.x = 0.25
	for i: int in 6:
		ShapeKit.sphere(root, Vector3(0.22, 0.12, 0.14), ShapeKit.mat(goods), Vector3(-0.75 + i * 0.3, 0.96, 0.1))
	ShapeKit.label(root, title, 48, Vector3(0.0, 1.7, 0.42), 0.004)


static func sleds(root: Node3D) -> void:
	for i: int in 2:
		var x: float = -0.6 + i * 1.2
		var body: StandardMaterial3D = ShapeKit.mat(RED if i == 0 else BLUE)
		ShapeKit.box(root, Vector3(0.7, 0.12, 1.6), body, Vector3(x, 0.3, 0.0))
		for s: float in [-0.3, 0.3]:
			ShapeKit.box(root, Vector3(0.05, 0.05, 1.8), ShapeKit.mat(PropKit.IRON, 0.4), Vector3(x + s, 0.06, 0.0))
			ShapeKit.box(root, Vector3(0.05, 0.2, 0.05), ShapeKit.mat(PropKit.IRON, 0.4), Vector3(x + s, 0.17, 0.5))
		ShapeKit.box(root, Vector3(0.55, 0.35, 0.6), ShapeKit.mat(PropKit.ICE, 0.1, 0.2), Vector3(x, 0.55, -0.3))


static func quarry_cart(root: Node3D) -> void:
	ShapeKit.box(root, Vector3(1.2, 0.6, 0.8), ShapeKit.mat(W), Vector3(0.0, 0.65, 0.0))
	for x: float in [-0.45, 0.45]:
		for z: float in [-0.42, 0.42]:
			var wheel: MeshInstance3D = ShapeKit.cylinder(root, 0.28, 0.28, 0.08, ShapeKit.mat(D), Vector3(x, 0.28, z))
			wheel.rotation.x = PI * 0.5
	for i: int in 3:
		ShapeKit.box(root, Vector3(0.35, 0.3, 0.35), ShapeKit.mat(PropKit.ICE, 0.1, 0.2), Vector3(-0.35 + i * 0.35, 1.05, 0.0))


static func plough(root: Node3D) -> void:
	ShapeKit.box(root, Vector3(1.0, 0.7, 1.6), ShapeKit.mat(Color(0.95, 0.7, 0.15)), Vector3(0.0, 0.6, 0.0))
	ShapeKit.box(root, Vector3(0.8, 0.5, 0.6), ShapeKit.mat(PropKit.ICE, 0.1), Vector3(0.0, 1.2, -0.3))
	var blade: MeshInstance3D = ShapeKit.box(root, Vector3(2.0, 0.6, 0.08), ShapeKit.mat(Color(0.6, 0.62, 0.65), 0.4), Vector3(0.0, 0.35, 1.0))
	blade.rotation.x = -0.3
	for z: float in [-0.5, 0.5]:
		var wheel: MeshInstance3D = ShapeKit.cylinder(root, 0.3, 0.3, 1.1, ShapeKit.mat(PropKit.IRON), Vector3(0.0, 0.3, z))
		wheel.rotation.z = PI * 0.5


static func ice_rink(root: Node3D) -> void:
	var ice: StandardMaterial3D = ShapeKit.mat(Color(0.8, 0.92, 1.0), 0.05, 0.15)
	ShapeKit.cylinder(root, 3.0, 3.0, 0.06, ice, Vector3(0.0, 0.03, 0.0))
	var rail: StandardMaterial3D = ShapeKit.mat(RED)
	for i: int in 16:
		var a: float = TAU * i / 16.0
		var b: float = TAU * (i + 1) / 16.0
		ShapeKit.stick(root, Vector3(cos(a) * 3.05, 0.4, sin(a) * 3.05), Vector3(cos(b) * 3.05, 0.4, sin(b) * 3.05), 0.04, rail)
		ShapeKit.box(root, Vector3(0.06, 0.4, 0.06), ShapeKit.mat(PropKit.SNOW), Vector3(cos(a) * 3.05, 0.2, sin(a) * 3.05))


static func bell_tower(root: Node3D) -> void:
	var stone: StandardMaterial3D = ShapeKit.mat(Color(0.85, 0.85, 0.88))
	ShapeKit.box(root, Vector3(1.6, 4.0, 1.6), stone, Vector3(0.0, 2.0, 0.0))
	for x: float in [-0.65, 0.65]:
		for z: float in [-0.65, 0.65]:
			ShapeKit.box(root, Vector3(0.3, 1.4, 0.3), stone, Vector3(x, 4.7, z))
	ShapeKit.cylinder(root, 0.0, 1.25, 1.2, ShapeKit.mat(BLUE), Vector3(0.0, 6.0, 0.0))
	ShapeKit.cylinder(root, 0.15, 0.4, 0.55, ShapeKit.mat(GOLD, 0.3), Vector3(0.0, 4.75, 0.0))
	ShapeKit.box(root, Vector3(0.8, 0.8, 0.05), ShapeKit.mat(Color(0.98, 0.95, 0.85)), Vector3(0.0, 3.3, 0.82))


## A big decorated tree with lights and a star (Winter Festival).
static func festival_tree(root: Node3D) -> void:
	var tree: Node3D = Node3D.new()
	tree.scale = Vector3.ONE * 1.8
	root.add_child(tree)
	PropKit.pine(tree)
	var colours: Array[Color] = [RED, GOLD, BLUE, Color(0.4, 0.85, 0.45)]
	for i: int in 18:
		var a: float = i * 2.4
		var h: float = 1.6 + (i % 6) * 0.55
		var r: float = 1.75 * (1.0 - (h - 1.2) / 4.6)
		ShapeKit.sphere(root, Vector3.ONE * 0.16, ShapeKit.mat(colours[i % 4], 0.3, 1.5), Vector3(cos(a) * r, h, sin(a) * r))
	ShapeKit.sphere(root, Vector3.ONE * 0.35, ShapeKit.mat(GOLD, 0.2, 3.0), Vector3(0.0, 5.6, 0.0))


static func brass_scales(root: Node3D) -> void:
	var brass: StandardMaterial3D = ShapeKit.mat(GOLD, 0.25)
	ShapeKit.cylinder(root, 0.12, 0.16, 0.05, brass, Vector3(0.0, 0.025, 0.0))
	ShapeKit.cylinder(root, 0.02, 0.02, 0.45, brass, Vector3(0.0, 0.25, 0.0))
	ShapeKit.box(root, Vector3(0.6, 0.03, 0.03), brass, Vector3(0.0, 0.48, 0.0))
	for x: float in [-0.28, 0.28]:
		ShapeKit.cylinder(root, 0.12, 0.06, 0.05, brass, Vector3(x, 0.3, 0.0))
		ShapeKit.stick(root, Vector3(x, 0.32, 0.0), Vector3(x, 0.47, 0.0), 0.006, brass)


## A striped awning on two posts, 3 m wide, over a counter.
static func awning(root: Node3D) -> void:
	for x: float in [-1.5, 1.5]:
		ShapeKit.cylinder(root, 0.05, 0.05, 2.5, ShapeKit.mat(PropKit.SNOW), Vector3(x, 1.25, 0.9))
	for i: int in 7:
		var stripe: MeshInstance3D = ShapeKit.box(root, Vector3(0.44, 0.04, 1.2),
				ShapeKit.mat(RED if i % 2 == 0 else Color(0.97, 0.97, 0.95)), Vector3(-1.32 + i * 0.44, 2.45, 0.4))
		stripe.rotation.x = 0.3


static func auction_bell(root: Node3D) -> void:
	ShapeKit.cylinder(root, 0.05, 0.07, 2.2, ShapeKit.mat(D), Vector3(0.0, 1.1, 0.0))
	ShapeKit.box(root, Vector3(0.6, 0.08, 0.08), ShapeKit.mat(D), Vector3(0.2, 2.15, 0.0))
	ShapeKit.cylinder(root, 0.06, 0.2, 0.3, ShapeKit.mat(GOLD, 0.25), Vector3(0.42, 1.9, 0.0))


static func export_crates(root: Node3D) -> void:
	var spots: Array[Vector3] = [Vector3(-0.5, 0.35, 0.0), Vector3(0.3, 0.35, 0.1), Vector3(-0.1, 1.05, 0.05), Vector3(0.9, 0.35, -0.2)]
	for i: int in spots.size():
		ShapeKit.box(root, Vector3(0.7, 0.7, 0.7), ShapeKit.mat(W.darkened(0.06 * i)), spots[i])
		ShapeKit.box(root, Vector3(0.72, 0.1, 0.72), ShapeKit.mat(D), spots[i] + Vector3(0.0, 0.2, 0.0))
	ShapeKit.label(root, "EXPORT", 36, Vector3(-0.5, 0.35, 0.37), 0.004)


static func caravan(root: Node3D) -> void:
	for i: int in 3:
		var z: float = -i * 2.0
		ShapeKit.box(root, Vector3(1.0, 0.5, 1.7), ShapeKit.mat(W), Vector3(0.0, 0.45, z))
		for s: float in [-0.42, 0.42]:
			ShapeKit.box(root, Vector3(0.05, 0.05, 1.9), ShapeKit.mat(PropKit.IRON), Vector3(s, 0.08, z))
		ShapeKit.box(root, Vector3(0.8, 0.5, 1.2), ShapeKit.mat(PropKit.ICE, 0.1, 0.2), Vector3(0.0, 0.95, z))
		if i < 2:
			ShapeKit.stick(root, Vector3(0.0, 0.4, z - 0.85), Vector3(0.0, 0.4, z - 1.15), 0.03, ShapeKit.mat(D))
	ShapeKit.box(root, Vector3(1.2, 0.08, 0.6), ShapeKit.mat(BLUE), Vector3(0.0, 1.4, -4.0))


static func golden_counter(root: Node3D) -> void:
	var gold: StandardMaterial3D = ShapeKit.mat(GOLD, 0.2, 0.3)
	ShapeKit.box(root, Vector3(2.6, 0.08, 0.12), gold, Vector3(0.0, 1.0, 0.0))
	for x: float in [-1.3, 1.3]:
		ShapeKit.sphere(root, Vector3.ONE * 0.2, gold, Vector3(x, 1.12, 0.0))


static func licence_plaque(root: Node3D) -> void:
	ShapeKit.box(root, Vector3(0.5, 0.36, 0.03), ShapeKit.mat(Color(0.95, 0.92, 0.8)), Vector3(0.0, 0.18, 0.0))
	ShapeKit.box(root, Vector3(0.56, 0.42, 0.02), ShapeKit.mat(GOLD, 0.3), Vector3(0.0, 0.18, -0.01))
	ShapeKit.label(root, "LICENSED\nBROKER", 24, Vector3(0.0, 0.18, 0.02), 0.0025).modulate = Color(0.2, 0.15, 0.1)


static func stand_lanterns(root: Node3D) -> void:
	for x: float in [-1.4, 1.4]:
		ShapeKit.stick(root, Vector3(x, 0.0, 0.0), Vector3(x, 0.3, 0.0), 0.01, ShapeKit.mat(PropKit.IRON))
		ShapeKit.box(root, Vector3(0.18, 0.24, 0.18), ShapeKit.mat(PropKit.WARM, 0.3, 2.5), Vector3(x, -0.12, 0.0))


static func stand_flags(root: Node3D) -> void:
	for x: float in [-1.6, 1.6]:
		ShapeKit.cylinder(root, 0.03, 0.04, 3.4, ShapeKit.mat(PropKit.SNOW), Vector3(x, 1.7, 0.0))
		ShapeKit.box(root, Vector3(0.6, 0.4, 0.02), ShapeKit.mat(BLUE if x < 0.0 else RED), Vector3(x + 0.3, 3.15, 0.0))


static func gold_sign(root: Node3D) -> void:
	ShapeKit.box(root, Vector3(2.2, 0.5, 0.08), ShapeKit.mat(GOLD, 0.2, 0.4), Vector3(0.0, 0.25, 0.0))
	ShapeKit.label(root, "FINEST ICE", 56, Vector3(0.0, 0.25, 0.05), 0.004).modulate = Color(0.3, 0.18, 0.05)
