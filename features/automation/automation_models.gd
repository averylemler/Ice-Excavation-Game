class_name AutomationModels
## Builds the placeholder models for automation from simple shapes: the Ice
## Robot (and the tripod marking its bore at the surface), the Hopper, a
## conveyor belt and the Block Compactor. Each model's origin is where it
## stands. Used only by AutomationView. Must NOT contain game rules.

const BELT_WIDTH: float = 0.6
const BELT_HEIGHT: float = 0.45
const HOPPER_TOP: float = 2.6
const COMPACTOR_SIZE: Vector3 = Vector3(1.4, 1.3, 1.4)
const CHUTE_SIZE: Vector3 = Vector3(1.3, 1.1, 1.3)

static var _materials: Dictionary[String, StandardMaterial3D] = {}


## A shared material by name: robot, metal, dark, belt, hopper, ice, clear, polished, compactor, chute, splitter, sorter, silo, polisher, gold,
## glow, arrow_live / arrow_idle (belt arrows on / off the line), ghost /
## ghost_bad (the see-through belt while laying one; bad = can't go there).
static func material(kind: String) -> StandardMaterial3D:
	if _materials.has(kind):
		return _materials[kind]
	var m: StandardMaterial3D = StandardMaterial3D.new()
	match kind:
		"robot":
			m.albedo_color = Color(0.96, 0.7, 0.12)
			m.roughness = 0.45
		"metal":
			m.albedo_color = Color(0.62, 0.65, 0.7)
			m.metallic = 0.8
			m.roughness = 0.35
		"dark":
			m.albedo_color = Color(0.13, 0.14, 0.16)
		"belt":
			m.albedo_color = Color(0.1, 0.1, 0.11)
			m.roughness = 0.9
		"hopper":
			m.albedo_color = Color(0.22, 0.48, 0.78)
			m.metallic = 0.4
			m.roughness = 0.5
		"compactor":
			m.albedo_color = Color(0.85, 0.3, 0.22)
			m.roughness = 0.5
		"chute":
			m.albedo_color = Color(0.2, 0.62, 0.38)
			m.roughness = 0.5
		"gold":
			m.albedo_color = Color(1.0, 0.78, 0.2)
			m.metallic = 0.7
			m.roughness = 0.3
		"ice":
			m.albedo_color = Color(0.78, 0.9, 1.0, 0.85)
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.roughness = 0.1
			m.metallic_specular = 0.9
		"clear":
			m.albedo_color = Color(0.45, 0.85, 1.0, 0.55)
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.roughness = 0.02
			m.metallic_specular = 1.0
			m.emission_enabled = true
			m.emission = Color(0.2, 0.55, 0.8)
			m.emission_energy_multiplier = 0.6
		"polished":
			m.albedo_color = Color(0.93, 0.97, 1.0, 0.95)
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.roughness = 0.03
			m.metallic_specular = 1.0
		"splitter":
			m.albedo_color = Color(0.93, 0.55, 0.15)
			m.roughness = 0.5
		"sorter":
			m.albedo_color = Color(0.52, 0.34, 0.75)
			m.roughness = 0.5
		"silo":
			m.albedo_color = Color(0.75, 0.8, 0.85)
			m.metallic = 0.5
			m.roughness = 0.4
		"polisher":
			m.albedo_color = Color(0.12, 0.6, 0.68)
			m.roughness = 0.4
		"glow":
			m.albedo_color = Color(1.0, 0.85, 0.4)
			m.emission_enabled = true
			m.emission = Color(1.0, 0.8, 0.35)
			m.emission_energy_multiplier = 3.0
		"arrow_live":
			m.albedo_color = Color(0.55, 1.0, 0.35)
			m.emission_enabled = true
			m.emission = Color(0.45, 1.0, 0.25)
			m.emission_energy_multiplier = 1.6
		"arrow_idle":
			m.albedo_color = Color(0.96, 0.7, 0.12)
			m.roughness = 0.6
		"ghost", "ghost_bad":
			m.albedo_color = Color(0.4, 0.9, 1.0, 0.35) if kind == "ghost" else Color(1.0, 0.3, 0.25, 0.4)
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
	_materials[kind] = m
	return m


## An Ice Robot: a yellow body on a spinning drill, legs braced against the
## bore wall, and a launcher barrel on top (named "Barrel", aimed by the view).
static func robot(bore_radius: float) -> Node3D:
	var root: Node3D = Node3D.new()
	var drill: MeshInstance3D = _cylinder(root, 0.36, 0.03, 0.5, Vector3(0.0, 0.25, 0.0), material("metal"))
	drill.name = "Drill"
	_box(root, Vector3(0.9, 0.6, 0.9), Vector3(0.0, 0.8, 0.0), material("robot"))
	_box(root, Vector3(0.95, 0.08, 0.95), Vector3(0.0, 1.12, 0.0), material("dark"))
	for i: int in 4:
		var leg: MeshInstance3D = _box(root, Vector3(bore_radius * 2.0 - 0.1, 0.08, 0.1), Vector3(0.0, 0.65, 0.0), material("dark"))
		leg.rotation.y = PI * 0.25 + PI * 0.5 * i
	var barrel: Node3D = Node3D.new()
	barrel.name = "Barrel"
	barrel.position = Vector3(0.0, 1.25, 0.0)
	root.add_child(barrel)
	var tube: MeshInstance3D = _cylinder(barrel, 0.13, 0.16, 0.8, Vector3(0.0, 0.0, -0.4), material("metal"))
	tube.rotation.x = PI * 0.5
	var lamp: MeshInstance3D = _sphere(root, 0.08, Vector3(0.0, 0.85, 0.47), material("glow"))
	var light: OmniLight3D = OmniLight3D.new()
	light.light_color = Color(1.0, 0.85, 0.55)
	light.omni_range = 5.0
	light.light_energy = 1.5
	light.shadow_enabled = false
	lamp.add_child(light)
	return root


## The tripod standing over a robot's bore at the surface, with a beacon so
## you can find your robots from camp.
static func tripod() -> Node3D:
	var root: Node3D = Node3D.new()
	for i: int in 3:
		var angle: float = TAU * i / 3.0
		var leg: MeshInstance3D = strut(root, 0.04, material("robot"))
		aim_strut(leg, Vector3(cos(angle) * 1.1, 0.0, sin(angle) * 1.1), Vector3(0.0, 1.9, 0.0))
	_sphere(root, 0.12, Vector3(0.0, 1.95, 0.0), material("glow"))
	return root


## The Hopper: a blue funnel on four legs with a chute; the ice inside is a
## child named "Fill" (scaled by the view).
static func hopper() -> Node3D:
	var root: Node3D = Node3D.new()
	for corner: Vector2 in [Vector2(-0.7, -0.7), Vector2(0.7, -0.7), Vector2(-0.7, 0.7), Vector2(0.7, 0.7)]:
		_box(root, Vector3(0.12, 1.7, 0.12), Vector3(corner.x, 0.85, corner.y), material("metal"))
	_cylinder(root, 1.25, 0.4, 1.0, Vector3(0.0, 2.1, 0.0), material("hopper"))
	var fill: MeshInstance3D = _cylinder(root, 1.12, 1.12, 1.0, Vector3(0.0, 2.1, 0.0), material("ice"))
	fill.name = "Fill"
	_box(root, Vector3(0.5, 0.4, 1.2), Vector3(0.0, 1.45, 0.6), material("hopper"))
	return root


## One conveyor belt that carries ice from `from` to `to` (world), as a node
## placed at `from`: rubber belt, side rails, legs, and arrows (a BeltArrows
## named "Arrows") pointing the way the ice rides. `live` = part of the line
## from the hopper: bright arrows sliding at `speed` m/s; otherwise still,
## dull arrows.
static func belt(from: Vector3, to: Vector3, live: bool, speed: float) -> Node3D:
	var root: Node3D = Node3D.new()
	var flat: Vector3 = Vector3(to.x - from.x, 0.0, to.z - from.z)
	var length: float = flat.length()
	root.basis = Basis.looking_at(flat.normalized(), Vector3.UP) if length > 0.01 else Basis.IDENTITY
	_box(root, Vector3(BELT_WIDTH, 0.08, length), Vector3(0.0, BELT_HEIGHT, -length * 0.5), material("belt"))
	for side: float in [-1.0, 1.0]:
		_box(root, Vector3(0.06, 0.14, length), Vector3(side * (BELT_WIDTH * 0.5 + 0.03), BELT_HEIGHT + 0.05, -length * 0.5), material("metal"))
	var legs: int = maxi(2, ceili(length / 2.0) + 1)
	for i: int in legs:
		_box(root, Vector3(0.08, BELT_HEIGHT, 0.08), Vector3(0.0, BELT_HEIGHT * 0.5, -length * i / (legs - 1)), material("metal"))
	var arrows: BeltArrows = BeltArrows.new()
	arrows.name = "Arrows"
	arrows.position = Vector3(0.0, BELT_HEIGHT + 0.05, 0.0)
	root.add_child(arrows)
	arrows.setup(length, material("arrow_live" if live else "arrow_idle"), speed if live else 0.0)
	return root


## The see-through belt shown while laying one, 1 m long along -Z (stretch
## the child "Strip" in z), with sliding arrows ("Arrows", a BeltArrows).
static func belt_preview(speed: float) -> Node3D:
	var root: Node3D = Node3D.new()
	var strip: MeshInstance3D = _box(root, Vector3(BELT_WIDTH, 0.1, 1.0), Vector3(0.0, 0.0, -0.5), material("ghost"))
	strip.name = "Strip"
	strip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var arrows: BeltArrows = BeltArrows.new()
	arrows.name = "Arrows"
	arrows.position = Vector3(0.0, 0.07, 0.0)
	root.add_child(arrows)
	arrows.setup(1.0, material("arrow_live"), speed)
	return root


## A glowing post marking where a belt being laid starts.
static func belt_start_marker() -> Node3D:
	var root: Node3D = Node3D.new()
	_cylinder(root, 0.05, 0.05, 1.4, Vector3(0.0, 0.7, 0.0), material("arrow_live"))
	_sphere(root, 0.16, Vector3(0.0, 1.45, 0.0), material("arrow_live"))
	_cylinder(root, 0.45, 0.45, 0.04, Vector3(0.0, 0.02, 0.0), material("ghost"))
	return root


## The Block Compactor: a red press with a steel plate on top (named "Plate").
static func compactor() -> Node3D:
	var root: Node3D = Node3D.new()
	_box(root, COMPACTOR_SIZE, Vector3(0.0, COMPACTOR_SIZE.y * 0.5, 0.0), material("compactor"))
	for side: float in [-1.0, 1.0]:
		_box(root, Vector3(0.12, 1.1, 0.12), Vector3(side * 0.55, COMPACTOR_SIZE.y + 0.55, 0.0), material("metal"))
	_box(root, Vector3(1.3, 0.12, 0.3), Vector3(0.0, COMPACTOR_SIZE.y + 1.1, 0.0), material("metal"))
	var plate: MeshInstance3D = _box(root, Vector3(1.0, 0.15, 1.0), Vector3(0.0, COMPACTOR_SIZE.y + 0.5, 0.0), material("metal"))
	plate.name = "Plate"
	_box(root, Vector3(0.9, 0.08, 0.8), Vector3(0.0, 0.35, COMPACTOR_SIZE.z * 0.5 + 0.4), material("metal"))
	return root


## The Trading Chute (Avery): a green bin with a funnel on top that takes
## whatever a belt brings and sells it to the bear shop, with a gold coin on
## the front so you can tell it from the compactor.
static func chute() -> Node3D:
	var root: Node3D = Node3D.new()
	_box(root, CHUTE_SIZE, Vector3(0.0, CHUTE_SIZE.y * 0.5, 0.0), material("chute"))
	_cylinder(root, 0.75, 0.35, 0.6, Vector3(0.0, CHUTE_SIZE.y + 0.3, 0.0), material("metal"))
	_box(root, Vector3(1.36, 0.1, 1.36), Vector3(0.0, CHUTE_SIZE.y, 0.0), material("gold"))
	var coin: MeshInstance3D = _cylinder(root, 0.32, 0.32, 0.06, Vector3(0.0, 0.62, CHUTE_SIZE.z * 0.5 + 0.03), material("gold"))
	coin.rotation.x = PI * 0.5
	_box(root, Vector3(0.05, 1.2, 0.05), Vector3(0.55, CHUTE_SIZE.y + 0.6, -0.55), material("metal"))
	_box(root, Vector3(0.45, 0.28, 0.03), Vector3(0.78, CHUTE_SIZE.y + 1.05, -0.55), material("gold"))
	return root


## A thin rod (its own mesh) under `parent`; place it with aim_strut().
static func strut(parent: Node3D, radius: float, m: Material) -> MeshInstance3D:
	return _cylinder(parent, radius, radius, 1.0, Vector3.ZERO, m)


## Stretches a strut() between two points in its parent's space.
static func aim_strut(rod: MeshInstance3D, from: Vector3, to: Vector3) -> void:
	var along: Vector3 = to - from
	var length: float = maxf(along.length(), 0.01)
	(rod.mesh as CylinderMesh).height = length
	var up: Vector3 = along / length
	var side: Vector3 = up.cross(Vector3.FORWARD if absf(up.z) < 0.9 else Vector3.RIGHT).normalized()
	rod.transform = Transform3D(Basis(side, up, side.cross(up)), (from + to) * 0.5)


## A cube of ice `size` m across (flying chunks, loads on the belt, blocks).
static func ice_cube(size: float) -> MeshInstance3D:
	var mesh: BoxMesh = BoxMesh.new()
	mesh.size = Vector3.ONE * size
	var view: MeshInstance3D = MeshInstance3D.new()
	view.mesh = mesh
	view.material_override = material("ice")
	view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return view


## A floating sign at `at` under `parent` (heading in `accent`), shown when close.
static func sign(parent: Node3D, at: Vector3, accent: Color = UiStyle.config().ice_blue) -> SignTag:
	return SignTag.make(parent, at, "", accent)


static func _box(parent: Node3D, size: Vector3, at: Vector3, m: Material) -> MeshInstance3D:
	var mesh: BoxMesh = BoxMesh.new()
	mesh.size = size
	return _add(parent, mesh, at, m)


static func _cylinder(parent: Node3D, top: float, bottom: float, height: float, at: Vector3, m: Material) -> MeshInstance3D:
	var mesh: CylinderMesh = CylinderMesh.new()
	mesh.top_radius = top
	mesh.bottom_radius = bottom
	mesh.height = height
	mesh.radial_segments = 20
	return _add(parent, mesh, at, m)


static func _sphere(parent: Node3D, radius: float, at: Vector3, m: Material) -> MeshInstance3D:
	var mesh: SphereMesh = SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	return _add(parent, mesh, at, m)


static func _add(parent: Node3D, mesh: Mesh, at: Vector3, m: Material) -> MeshInstance3D:
	var view: MeshInstance3D = MeshInstance3D.new()
	view.mesh = mesh
	view.material_override = m
	view.position = at
	parent.add_child(view)
	return view
