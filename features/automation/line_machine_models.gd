class_name LineMachineModels
## Placeholder models for the machines along a conveyor line, from simple
## shapes: Belt Splitter, Sorter, Storage Silo and Ice Polisher. Each origin
## is where the machine stands; belts plug in 1 m from it, all round.
## Looks only. Must NOT contain game rules.

const LOW: Vector3 = Vector3(1.4, 1.0, 1.4)
const SILO_SIZE: Vector3 = Vector3(1.9, 4.0, 1.9)
const POLISHER_SIZE: Vector3 = Vector3(1.4, 1.5, 1.4)
## The band on a Sorter's side for each of its belts out, first to last.
const BELT_COLORS: Array[Color] = [Color(0.95, 0.95, 1.0), Color(0.3, 0.65, 1.0), Color(1.0, 0.75, 0.25)]


## The model of a machine kind (LineMachineList).
static func build(kind: String) -> Node3D:
	match kind:
		LineMachineList.SPLITTER:
			return _splitter()
		LineMachineList.SORTER:
			return _sorter()
		LineMachineList.SILO:
			return _silo()
	return _polisher()


## The box around a machine kind (aiming, walking into it).
static func size_of(kind: String) -> Vector3:
	if kind == LineMachineList.SILO:
		return SILO_SIZE
	return POLISHER_SIZE if kind == LineMachineList.POLISHER else LOW


static func _mat(kind: String) -> StandardMaterial3D:
	return AutomationModels.material(kind)


# An orange turntable box with a wedge that parts the ice two ways.
static func _splitter() -> Node3D:
	var root: Node3D = Node3D.new()
	ShapeKit.box(root, LOW, _mat("splitter"), Vector3(0.0, LOW.y * 0.5, 0.0))
	ShapeKit.box(root, Vector3(1.5, 0.08, 1.5), _mat("dark"), Vector3(0.0, LOW.y, 0.0))
	for side: float in [-1.0, 1.0]:
		var arm: MeshInstance3D = ShapeKit.box(root, Vector3(0.16, 0.08, 0.9), _mat("arrow_live"), Vector3(side * 0.28, LOW.y + 0.1, 0.12))
		arm.rotation.y = side * 0.6
		var tip: MeshInstance3D = ShapeKit.cylinder(root, 0.0, 0.2, 0.32, _mat("arrow_live"), Vector3(side * 0.6, LOW.y + 0.1, 0.52))
		tip.rotation = Vector3(PI * 0.5, side * 0.6, 0.0)
	ShapeKit.box(root, Vector3(0.16, 0.08, 0.5), _mat("arrow_live"), Vector3(0.0, LOW.y + 0.1, -0.45))
	return root


# A purple box with a scanning arch and a coloured band for each belt out.
static func _sorter() -> Node3D:
	var root: Node3D = Node3D.new()
	ShapeKit.box(root, LOW, _mat("sorter"), Vector3(0.0, LOW.y * 0.5, 0.0))
	for i: int in BELT_COLORS.size():
		ShapeKit.box(root, Vector3(1.46, 0.12, 1.46), ShapeKit.mat(BELT_COLORS[i], 0.4, 0.3), Vector3(0.0, 0.3 + i * 0.22, 0.0))
	for side: float in [-1.0, 1.0]:
		ShapeKit.box(root, Vector3(0.12, 1.0, 0.3), _mat("metal"), Vector3(side * 0.6, LOW.y + 0.5, 0.0))
	ShapeKit.box(root, Vector3(1.32, 0.2, 0.34), _mat("metal"), Vector3(0.0, LOW.y + 1.0, 0.0))
	ShapeKit.box(root, Vector3(1.0, 0.06, 0.1), _mat("glow"), Vector3(0.0, LOW.y + 0.88, 0.0))
	return root


# A tall steel tank with a window; the ice inside is the child "Fill".
static func _silo() -> Node3D:
	var root: Node3D = Node3D.new()
	for corner: Vector2 in [Vector2(-0.65, -0.65), Vector2(0.65, -0.65), Vector2(-0.65, 0.65), Vector2(0.65, 0.65)]:
		ShapeKit.box(root, Vector3(0.14, 1.0, 0.14), _mat("dark"), Vector3(corner.x, 0.5, corner.y))
	ShapeKit.cylinder(root, 0.95, 0.3, 0.6, _mat("silo"), Vector3(0.0, 0.9, 0.0))
	ShapeKit.cylinder(root, 0.95, 0.95, 2.2, _mat("silo"), Vector3(0.0, 2.3, 0.0))
	ShapeKit.cylinder(root, 0.2, 1.0, 0.5, _mat("hopper"), Vector3(0.0, 3.65, 0.0))
	for y: float in [1.4, 2.3, 3.2]:
		ShapeKit.cylinder(root, 0.99, 0.99, 0.08, _mat("metal"), Vector3(0.0, y, 0.0))
	ShapeKit.box(root, Vector3(0.44, 1.9, 0.1), _mat("dark"), Vector3(0.0, 2.3, 0.93))
	var fill: MeshInstance3D = ShapeKit.box(root, Vector3(0.32, 1.8, 0.08), _mat("clear"), Vector3(0.0, 2.3, 0.97))
	fill.name = "Fill"
	return root


# A teal bench with a big buffing wheel (the child "Wheel") on a frame.
static func _polisher() -> Node3D:
	var root: Node3D = Node3D.new()
	ShapeKit.box(root, Vector3(1.4, 0.75, 1.4), _mat("polisher"), Vector3(0.0, 0.375, 0.0))
	ShapeKit.box(root, Vector3(1.46, 0.08, 1.46), _mat("metal"), Vector3(0.0, 0.78, 0.0))
	for side: float in [-1.0, 1.0]:
		ShapeKit.box(root, Vector3(0.12, 1.1, 0.2), _mat("metal"), Vector3(side * 0.55, 1.3, -0.2))
	var wheel: Node3D = Node3D.new()
	wheel.name = "Wheel"
	wheel.position = Vector3(0.0, 1.6, -0.2)
	root.add_child(wheel)
	var disc: MeshInstance3D = ShapeKit.cylinder(wheel, 0.5, 0.5, 0.32, ShapeKit.mat(Color(0.97, 0.93, 0.82), 1.0), Vector3.ZERO)
	disc.rotation.z = PI * 0.5
	for i: int in 3:
		var bar: MeshInstance3D = ShapeKit.box(wheel, Vector3(0.34, 0.92, 0.1), _mat("polisher"), Vector3.ZERO)
		bar.rotation.x = PI / 3.0 * i
	var axle: MeshInstance3D = ShapeKit.cylinder(wheel, 0.07, 0.07, 1.3, _mat("dark"), Vector3.ZERO)
	axle.rotation.z = PI * 0.5
	ShapeKit.box(root, Vector3.ONE * 0.4, _mat("clear"), Vector3(0.0, 1.02, 0.4))
	return root
