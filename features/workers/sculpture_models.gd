class_name SculptureModels
## The bear artist's ice sculptures, from simple shapes, tinted like the
## layer their ice came from. They stand on a snow block, face +z, and are
## about 2 m tall. Looks only. Must NOT change game state.

const SNOW: Color = Color(0.95, 0.97, 1.0)
const NAMES: PackedStringArray = ["Bear", "Penguin", "Ice Castle", "Leaping Fish", "Snowflake", "Swan"]


## The name of sculpture number `id`'s look.
static func name_of(id: int) -> String:
	return NAMES[posmod(id, NAMES.size())]


## Sculpture number `id` in ice of `tint`.
static func build(id: int, tint: Color) -> Node3D:
	var root: Node3D = Node3D.new()
	ShapeKit.box(root, Vector3(1.1, 0.4, 1.1), ShapeKit.mat(SNOW), Vector3(0.0, 0.2, 0.0))
	var ice: StandardMaterial3D = ShapeKit.mat(tint.lerp(Color(0.75, 0.92, 1.0), 0.35), 0.03, 0.25)
	ice.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ice.albedo_color.a = 0.8
	ice.metallic_specular = 1.0
	match posmod(id, NAMES.size()):
		0:
			_bear(root, ice)
		1:
			_penguin(root, ice)
		2:
			_castle(root, ice)
		3:
			_fish(root, ice)
		4:
			_snowflake(root, ice)
		5:
			_swan(root, ice)
	return root


static func _bear(root: Node3D, ice: Material) -> void:
	ShapeKit.sphere(root, Vector3(0.85, 1.0, 0.75), ice, Vector3(0.0, 0.85, 0.0))
	ShapeKit.sphere(root, Vector3(0.52, 0.48, 0.5), ice, Vector3(0.0, 1.52, 0.08))
	ShapeKit.sphere(root, Vector3(0.24, 0.18, 0.26), ice, Vector3(0.0, 1.46, 0.34))
	for x: float in [-1.0, 1.0]:
		ShapeKit.sphere(root, Vector3.ONE * 0.16, ice, Vector3(x * 0.19, 1.75, 0.05))
		ShapeKit.stick(root, Vector3(x * 0.38, 1.15, 0.1), Vector3(x * 0.62, 1.6, 0.25), 0.1, ice)  # waving paws
		ShapeKit.sphere(root, Vector3(0.28, 0.2, 0.42), ice, Vector3(x * 0.25, 0.5, 0.35))


static func _penguin(root: Node3D, ice: Material) -> void:
	ShapeKit.sphere(root, Vector3(0.7, 1.15, 0.62), ice, Vector3(0.0, 0.98, 0.0))
	ShapeKit.sphere(root, Vector3(0.46, 0.46, 0.46), ice, Vector3(0.0, 1.66, 0.04))
	var beak: MeshInstance3D = ShapeKit.cylinder(root, 0.0, 0.09, 0.28, ice, Vector3(0.0, 1.62, 0.36))
	beak.rotation.x = PI * 0.5
	for x: float in [-1.0, 1.0]:
		var wing: MeshInstance3D = ShapeKit.sphere(root, Vector3(0.12, 0.75, 0.34), ice, Vector3(x * 0.42, 1.0, 0.0))
		wing.rotation.z = x * 0.35
		ShapeKit.sphere(root, Vector3(0.26, 0.1, 0.36), ice, Vector3(x * 0.17, 0.45, 0.16))


static func _castle(root: Node3D, ice: Material) -> void:
	ShapeKit.box(root, Vector3(0.7, 0.7, 0.7), ice, Vector3(0.0, 0.75, 0.0))
	ShapeKit.cylinder(root, 0.2, 0.22, 1.1, ice, Vector3(0.0, 1.2, 0.0))
	ShapeKit.cylinder(root, 0.0, 0.3, 0.45, ice, Vector3(0.0, 1.97, 0.0))
	for x: float in [-0.38, 0.38]:
		for z: float in [-0.38, 0.38]:
			ShapeKit.cylinder(root, 0.14, 0.16, 1.0, ice, Vector3(x, 0.9, z))
			ShapeKit.cylinder(root, 0.0, 0.21, 0.35, ice, Vector3(x, 1.57, z))


static func _fish(root: Node3D, ice: Material) -> void:
	ShapeKit.cylinder(root, 0.12, 0.42, 0.6, ice, Vector3(0.0, 0.7, 0.0))  # the splash
	var fish: Node3D = Node3D.new()
	fish.position = Vector3(0.0, 1.4, 0.0)
	fish.rotation.z = 0.7
	root.add_child(fish)
	ShapeKit.sphere(fish, Vector3(1.1, 0.5, 0.3), ice, Vector3.ZERO)
	ShapeKit.sphere(fish, Vector3(0.4, 0.5, 0.1), ice, Vector3(0.0, 0.25, 0.0))
	for s: float in [-1.0, 1.0]:
		var fin: MeshInstance3D = ShapeKit.sphere(fish, Vector3(0.5, 0.18, 0.1), ice, Vector3(-0.66, s * 0.16, 0.0))
		fin.rotation.z = -s * 0.7


static func _snowflake(root: Node3D, ice: Material) -> void:
	var middle: Vector3 = Vector3(0.0, 1.3, 0.0)
	ShapeKit.cylinder(root, 0.07, 0.16, 0.4, ice, Vector3(0.0, 0.55, 0.0))
	ShapeKit.sphere(root, Vector3.ONE * 0.28, ice, middle)
	for i: int in 6:
		var dir: Vector3 = Vector3(sin(TAU * i / 6.0), cos(TAU * i / 6.0), 0.0)
		var across: Vector3 = Vector3(dir.y, -dir.x, 0.0)
		ShapeKit.stick(root, middle, middle + dir * 0.75, 0.05, ice)
		for s: float in [-1.0, 1.0]:
			ShapeKit.stick(root, middle + dir * 0.42, middle + dir * 0.62 + across * s * 0.2, 0.035, ice)


static func _swan(root: Node3D, ice: Material) -> void:
	ShapeKit.sphere(root, Vector3(0.65, 0.55, 1.0), ice, Vector3(0.0, 0.7, -0.05))
	var neck: PackedVector3Array = PackedVector3Array([Vector3(0, 0.75, 0.38), Vector3(0, 1.1, 0.56), Vector3(0, 1.45, 0.42),
		Vector3(0, 1.72, 0.36), Vector3(0, 1.82, 0.52)])
	for i: int in range(1, neck.size()):
		ShapeKit.stick(root, neck[i - 1], neck[i], 0.09, ice)
		ShapeKit.sphere(root, Vector3.ONE * 0.19, ice, neck[i])
	ShapeKit.stick(root, neck[4], neck[4] + Vector3(0.0, -0.1, 0.26), 0.04, ice)
	for x: float in [-1.0, 1.0]:
		var wing: MeshInstance3D = ShapeKit.sphere(root, Vector3(0.14, 0.7, 0.85), ice, Vector3(x * 0.32, 0.98, -0.2))
		wing.rotation = Vector3(-0.35, 0.0, -x * 0.3)
