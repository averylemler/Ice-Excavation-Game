class_name ShapeKit
## Small helpers that build placeholder models from Godot's primitive meshes
## (boxes, spheres, capsules, cylinders) with a plain coloured material.
## Shared by the village (polar bear, igloos) and the museum (owl, building).
## No game logic. Must NOT know about any feature.


## A plain material. emission > 0 makes it glow a little in its own colour.
static func mat(color: Color, roughness: float = 0.8, emission: float = 0.0) -> StandardMaterial3D:
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness
	if emission > 0.0:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = emission
	return m


## Adds a box of `size` centred at `pos` (in `parent` space).
static func box(parent: Node3D, size: Vector3, material: Material, pos: Vector3) -> MeshInstance3D:
	var mesh: BoxMesh = BoxMesh.new()
	mesh.size = size
	return add(parent, mesh, material, pos)


## Adds a sphere (or an ellipsoid: `size` is the full width, height, depth).
static func sphere(parent: Node3D, size: Vector3, material: Material, pos: Vector3) -> MeshInstance3D:
	var mesh: SphereMesh = SphereMesh.new()
	mesh.radius = 0.5
	mesh.height = 1.0
	mesh.radial_segments = 16
	mesh.rings = 8
	var mi: MeshInstance3D = add(parent, mesh, material, pos)
	mi.scale = size
	return mi


## Adds an upright cylinder (top radius can differ: a cone when 0).
static func cylinder(parent: Node3D, top: float, bottom: float, height: float, material: Material,
		pos: Vector3) -> MeshInstance3D:
	var mesh: CylinderMesh = CylinderMesh.new()
	mesh.top_radius = top
	mesh.bottom_radius = bottom
	mesh.height = height
	mesh.radial_segments = 12
	return add(parent, mesh, material, pos)


## Adds an upright capsule.
static func capsule(parent: Node3D, radius: float, height: float, material: Material, pos: Vector3) -> MeshInstance3D:
	var mesh: CapsuleMesh = CapsuleMesh.new()
	mesh.radius = radius
	mesh.height = height
	mesh.radial_segments = 12
	mesh.rings = 4
	return add(parent, mesh, material, pos)


## A thin cylinder from `a` to `b` (ropes, poles, sticks).
static func stick(parent: Node3D, a: Vector3, b: Vector3, radius: float, material: Material) -> MeshInstance3D:
	var mi: MeshInstance3D = cylinder(parent, radius, radius, maxf(a.distance_to(b), 0.001), material, (a + b) * 0.5)
	var up: Vector3 = (b - a).normalized()
	if up.length_squared() > 0.0:
		var side: Vector3 = up.cross(Vector3.FORWARD if absf(up.dot(Vector3.FORWARD)) < 0.99 else Vector3.RIGHT).normalized()
		mi.basis = Basis(side, up, side.cross(up))
	return mi


## A text sign facing +z, in the game's sign fonts (UiStyle): Lilita One for
## one-line names in capitals ("BEARVILLE"), Quicksand for the rest.
static func label(parent: Node3D, text: String, font_size: int, pos: Vector3, pixel_size: float = 0.004) -> Label3D:
	var l: Label3D = Label3D.new()
	l.text = text
	l.font_size = font_size
	l.pixel_size = pixel_size
	l.position = pos
	var title: bool = text != "" and text == text.to_upper() and not text.contains("\n")
	UiStyle.sign_text(l, title, UiStyle.config().cream)
	parent.add_child(l)
	return l


## label() on the front of `board` (a box): the board grows until the text
## fits on it with a margin (Avery: text must always fit on the sign).
static func board_label(parent: Node3D, board: MeshInstance3D, text: String, font_size: int,
		pixel_size: float = 0.004) -> Label3D:
	var depth: float = (board.mesh as BoxMesh).size.z if board.mesh is BoxMesh else 0.05
	var l: Label3D = label(parent, text, font_size, board.position + Vector3(0.0, 0.0, depth * 0.5 + 0.035), pixel_size)
	UiStyle.fit_board(l, board)
	return l


## Adds a mesh with a material at `pos`.
static func add(parent: Node3D, mesh: Mesh, material: Material, pos: Vector3) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = material
	mi.position = pos
	parent.add_child(mi)
	return mi
