class_name AutomationModels
## The models for automation: the Ice Robot (and the tripod marking its bore
## at the surface), the Hopper, conveyor belts, the Block Compactor and the
## Trading Chute, plus shared plain materials, loose ice and signs. The
## shapes are in robot_models.gd, yard_models.gd and belt_models.gd (built with
## MeshForge). Each model's origin is where it stands.
## Looks only. Must NOT contain game rules.

const BELT_WIDTH: float = 0.6
const BELT_HEIGHT: float = 0.45
const HOPPER_TOP: float = 2.6
const COMPACTOR_SIZE: Vector3 = Vector3(1.4, 1.3, 1.4)
const CHUTE_SIZE: Vector3 = Vector3(1.3, 1.1, 1.3)

## Height of the Block Compactor's press plate, waiting and pressing.
const PLATE_UP: float = 1.8
const PLATE_DOWN: float = 1.53

const Robots: GDScript = preload("res://features/automation/robot_models.gd")
const Yard: GDScript = preload("res://features/automation/yard_models.gd")
const Belts: GDScript = preload("res://features/automation/belt_models.gd")

static var _materials: Dictionary[String, StandardMaterial3D] = {}


## A shared material by name: robot, metal, dark, ice, ice_heap (inside a
## hopper), clear, polished, glow, arrow_live / arrow_idle (belt arrows on / off the line), ghost /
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
		"ice":
			m.albedo_color = Color(0.78, 0.9, 1.0, 0.85)
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.roughness = 0.1
			m.metallic_specular = 0.9
		"ice_heap":
			m.albedo_color = Color(0.62, 0.84, 0.97)
			m.roughness = 0.12
			m.metallic_specular = 0.9
			m.rim_enabled = true
			m.rim = 0.6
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


## An Ice Robot whose braces reach the wall of a bore `bore_radius` m wide.
## "Drill" spins; "Barrel" is the ice cannon on top, aimed by the view.
static func robot(bore_radius: float) -> Node3D:
	return Robots.call(&"robot", bore_radius) as Node3D


## The tripod standing over a robot's bore at the surface, with a winch and a
## beacon so you can find your robots from camp.
static func tripod() -> Node3D:
	return Robots.call(&"tripod") as Node3D


## The Hopper. The ice inside is the child "Fill", and the bar on its front
## the child "Gauge" (both scaled by the view).
static func hopper() -> Node3D:
	return Yard.call(&"hopper") as Node3D


## The Block Compactor: a four-post press; its ram is the child "Plate".
static func compactor() -> Node3D:
	return Yard.call(&"compactor") as Node3D


## The Trading Chute (Avery): a green bin with a funnel on top that takes
## whatever a belt brings and sells it to the bear shop, with a gold coin on
## the front so you can tell it from the compactor.
static func chute() -> Node3D:
	return Yard.call(&"chute") as Node3D


## One conveyor belt that carries ice from `from` to `to` (world), as a node
## placed at `from`, with arrows (a BeltArrows named "Arrows") pointing the
## way the ice rides. `live` = part of the line from the hopper: bright
## arrows sliding at `speed` m/s; otherwise still, dull arrows.
static func belt(from: Vector3, to: Vector3, live: bool, speed: float) -> Node3D:
	return Belts.call(&"belt", from, to, live, speed) as Node3D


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
	var wide: float = snappedf(size, 0.02)
	var view: MeshInstance3D = MeshInstance3D.new()
	view.mesh = MeshForge.kept("ice_cube_%.2f" % wide, MeshForge.MOVING_PART,
			func(f: MeshForge) -> void: f.paint(&"white").box(Vector3.ONE * wide, Vector3.ZERO, wide * 0.09))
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
