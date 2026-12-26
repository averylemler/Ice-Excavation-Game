class_name LineMachineModels
## The machines along a conveyor line, built with MeshForge: Belt Splitter,
## Sorter, Storage Silo and Ice Polisher. Each origin is where the machine
## stands; belts plug in 1 m from it, all round, at the hatches.
## Looks only. Must NOT contain game rules.

const Parts: GDScript = preload("res://features/automation/machine_parts.gd")
const LOW: Vector3 = Vector3(1.4, 1.0, 1.4)
const SILO_SIZE: Vector3 = Vector3(1.9, 4.0, 1.9)
const POLISHER_SIZE: Vector3 = Vector3(1.4, 1.5, 1.4)
## The colour on a Sorter for each of its belts out, first to last.
const BELT_COLORS: Array[Color] = [Color(0.95, 0.95, 1.0), Color(0.3, 0.65, 1.0), Color(1.0, 0.75, 0.25)]


## The model of a machine kind (LineMachineList).
static func build(kind: String) -> Node3D:
	var root: Node3D = Node3D.new()
	match kind:
		LineMachineList.SPLITTER:
			MeshForge.show(root, MeshForge.kept("splitter", MeshForge.MACHINE, _splitter))
		LineMachineList.SORTER:
			MeshForge.show(root, MeshForge.kept("sorter", MeshForge.MACHINE, _sorter))
		LineMachineList.SILO:
			# The ice inside, seen through the window, is the child "Fill".
			MeshForge.show(root, MeshForge.kept("silo", MeshForge.MACHINE, _silo))
			ShapeKit.box(root, Vector3(0.32, 1.8, 0.08), AutomationModels.material("clear"), Vector3(0.0, 2.3, 0.97)).name = "Fill"
		_:
			# The buffing wheel (the child "Wheel") turns round the x axis.
			MeshForge.show(root, MeshForge.kept("polisher", MeshForge.MACHINE, _polisher))
			MeshForge.show(root, MeshForge.kept("polisher_wheel", MeshForge.MOVING_PART, _wheel), "Wheel", Vector3(0.0, 1.6, -0.2))
			ShapeKit.box(root, Vector3.ONE * 0.4, AutomationModels.material("clear"), Vector3(0.0, 1.06, 0.4))
	return root


## The box around a machine kind (aiming, walking into it).
static func size_of(kind: String) -> Vector3:
	if kind == LineMachineList.SILO:
		return SILO_SIZE
	return POLISHER_SIZE if kind == LineMachineList.POLISHER else LOW


# The box the low machines share: a skirt, painted panels and four hatches.
static func _cabinet(f: MeshForge, finish: StringName, height: float) -> void:
	f.paint(&"iron").box(Vector3(1.42, 0.12, 1.42), Vector3(0.0, 0.06, 0.0), 0.02)
	f.paint(finish).box(Vector3(1.32, height - 0.1, 1.32), Vector3(0.0, height * 0.5 + 0.03, 0.0), 0.05)
	Parts.call(&"ports", f, 0.655)
	f.paint(&"steel")
	for i: int in 4:
		f.at(Vector3.ZERO, Vector3(0.0, 90.0 * i, 0.0))
		Parts.call(&"bolts", f, PackedVector3Array([Vector3(-0.52, 0.2, 0.655), Vector3(0.52, 0.2, 0.655), Vector3(-0.52, height - 0.12, 0.655), Vector3(0.52, height - 0.12, 0.655)]), 0.026, Vector3(90.0, 0.0, 0.0))
	f.at()


# Ice comes in and is parted two ways: a steel wedge between glowing arrows.
static func _splitter(f: MeshForge) -> void:
	_cabinet(f, &"orange", LOW.y)
	f.paint(&"iron").box(Vector3(1.4, 0.08, 1.4), Vector3(0.0, LOW.y, 0.0), 0.02)
	f.paint(&"dark_steel").drum(0.6, 0.58, 0.04, Vector3(0.0, LOW.y + 0.035, 0.0), Vector3.ZERO, 32)
	var flat: Vector3 = Vector3(90.0, 0.0, 0.0)  # drawn from above: y in the outline is +z
	var up: Vector3 = Vector3(0.0, LOW.y + 0.095, 0.0)
	f.paint(&"green_glow").plate(PackedVector2Array([Vector2(-0.07, -0.5), Vector2(0.07, -0.5), Vector2(0.07, -0.2), Vector2(-0.07, -0.2)]), 0.04, up, 0.008, flat)
	for side: float in [-1.0, 1.0]:
		f.plate(PackedVector2Array([Vector2(side * 0.12, -0.12), Vector2(side * 0.24, -0.18), Vector2(side * 0.4, 0.09), Vector2(side * 0.48, 0.05),
				Vector2(side * 0.46, 0.33), Vector2(side * 0.21, 0.19), Vector2(side * 0.29, 0.15)]), 0.04, up, 0.008, flat)
	f.paint(&"steel").plate(PackedVector2Array([Vector2(0.0, -0.08), Vector2(0.09, 0.2), Vector2(-0.09, 0.2)]), 0.12, Vector3(0.0, LOW.y + 0.11, 0.0), 0.015, flat)
	for x: float in [-1.0, 1.0]:
		f.paint(&"iron").drum(0.05, 0.05, 0.05, Vector3(x * 0.58, LOW.y + 0.03, -0.58), Vector3.ZERO, 12)
		f.paint(&"warm_glow").ball(Vector3(0.08, 0.1, 0.08), Vector3(x * 0.58, LOW.y + 0.1, -0.58), 10)


# A scanning arch over the top, and each belt's colour round the corners.
static func _sorter(f: MeshForge) -> void:
	_cabinet(f, &"purple", LOW.y)
	f.paint(&"iron").box(Vector3(1.4, 0.08, 1.4), Vector3(0.0, LOW.y, 0.0), 0.02)
	for i: int in BELT_COLORS.size():
		f.tint(BELT_COLORS[i])
		for x: float in [-1.0, 1.0]:
			for z: float in [-1.0, 1.0]:
				f.box(Vector3(0.24, 0.1, 0.24), Vector3(x * 0.565, 0.32 + i * 0.2, z * 0.565), 0.03)
		f.box(Vector3(0.28, 0.05, 0.6), Vector3((i - 1) * 0.34, LOW.y + 0.055, 0.3), 0.012)  # the three lanes
	f.paint(&"rubber").box(Vector3(1.0, 0.03, 0.62), Vector3(0.0, LOW.y + 0.045, -0.34), 0.008)
	for side: float in [-1.0, 1.0]:
		f.paint(&"white").box(Vector3(0.15, 0.95, 0.34), Vector3(side * 0.6, LOW.y + 0.48, 0.0), 0.03)
		f.paint(&"iron").box(Vector3(0.2, 0.09, 0.42), Vector3(side * 0.6, LOW.y + 0.07, 0.0), 0.02)
		f.paint(&"cyan_glow").box(Vector3(0.012, 0.6, 0.05), Vector3(side * 0.521, LOW.y + 0.45, 0.0), 0.004)
	f.paint(&"white").box(Vector3(1.38, 0.22, 0.4), Vector3(0.0, LOW.y + 1.0, 0.0), 0.05)
	Parts.call(&"stripes", f, 0.9, 0.08, Vector3(0.0, LOW.y + 1.0, 0.2), 0.0)
	f.paint(&"warm_glow").box(Vector3(0.96, 0.03, 0.12), Vector3(0.0, LOW.y + 0.885, 0.0), 0.006)
	f.paint(&"glass").box(Vector3(0.3, 0.12, 0.26), Vector3(0.0, LOW.y + 1.15, 0.0), 0.03)
	f.paint(&"cyan_glow").drum(0.05, 0.05, 0.02, Vector3(0.0, LOW.y + 1.15, 0.125), Vector3(90.0, 0.0, 0.0), 16)
	f.paint(&"iron").rod(Vector3(0.45, LOW.y + 1.1, 0.0), Vector3(0.45, LOW.y + 1.4, 0.0), 0.01, 0.005)


# A corrugated steel tank with a window, a roof hatch and a ladder.
static func _silo(f: MeshForge) -> void:
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			Parts.call(&"leg", f, Vector3(x * 0.7, 0.0, z * 0.7), Vector3(x * 0.62, 1.4, z * 0.62), 0.06, &"iron")
		f.paint(&"iron").rod(Vector3(x * 0.69, 0.15, -0.69), Vector3(x * 0.64, 0.95, 0.64), 0.02, -1.0, 6).rod(Vector3(x * 0.69, 0.15, 0.69), Vector3(x * 0.64, 0.95, -0.64), 0.02, -1.0, 6)
	f.paint(&"steel").lathe(PackedVector2Array([Vector2(0.2, 0.5), Vector2(0.24, 0.62), Vector2(0.9, 1.24)]), Vector3.ZERO, Vector3.ZERO, 24)
	f.paint(&"iron").drum(0.24, 0.24, 0.12, Vector3(0.0, 0.42, 0.0), Vector3.ZERO, 16)
	var wall: PackedVector2Array = PackedVector2Array([Vector2(0.9, 1.24)])
	for i: int in 12:
		wall.append(Vector2(0.9, 1.27 + i * 0.18))
		wall.append(Vector2(0.925, 1.35 + i * 0.18))
	wall.append(Vector2(0.9, 3.42))
	f.paint(&"tin").lathe(wall, Vector3.ZERO, Vector3.ZERO, 28)
	f.paint(&"dark_steel")
	for y: float in [1.27, 2.35, 3.4]:
		f.drum(0.95, 0.95, 0.07, Vector3(0.0, y - 0.035, 0.0), Vector3.ZERO, 28, 0.01)
	f.paint(&"blue").lathe(PackedVector2Array([Vector2(1.0, 3.42), Vector2(1.0, 3.47), Vector2(0.24, 3.84), Vector2(0.0, 3.86)]), Vector3.ZERO, Vector3.ZERO, 28)
	for i: int in 12:  # seams down the roof
		var a: float = TAU * i / 12.0
		var out: Vector3 = Vector3(sin(a), 0.0, cos(a))
		f.rod(out * 0.99 + Vector3(0.0, 3.48, 0.0), out * 0.24 + Vector3(0.0, 3.845, 0.0), 0.014, -1.0, 6)
	f.paint(&"dark_steel").drum(0.22, 0.2, 0.12, Vector3(0.0, 3.82, 0.0), Vector3.ZERO, 16)
	# The window ("Fill" shows in it).
	f.paint(&"glass").box(Vector3(0.44, 1.94, 0.1), Vector3(0.0, 2.3, 0.9), 0.01)
	f.paint(&"dark_steel")
	for x: float in [-1.0, 1.0]:
		f.box(Vector3(0.06, 2.02, 0.16), Vector3(x * 0.21, 2.3, 0.95), 0.012)
	for y: float in [1.35, 1.8, 2.25, 2.7, 3.25]:
		f.box(Vector3(0.46, 0.05 if y > 1.4 and y < 3.2 else 0.09, 0.05), Vector3(0.0, y, 1.02), 0.01)
	# The ladder up the right side.
	f.paint(&"yellow")
	for z: float in [-0.18, 0.18]:
		f.tube(PackedVector3Array([Vector3(1.03, 0.1, z), Vector3(1.03, 3.62, z), Vector3(0.8, 3.72, z)]), 0.02)
	for i: int in 12:
		f.rod(Vector3(1.03, 0.35 + i * 0.27, -0.18), Vector3(1.03, 0.35 + i * 0.27, 0.18), 0.014, -1.0, 6)
	Parts.call(&"gauge", f, 0.09, Vector3(-0.42, 1.5, 0.82))


static func _polisher(f: MeshForge) -> void:
	_cabinet(f, &"teal", 0.84)
	f.paint(&"steel").box(Vector3(1.42, 0.07, 1.42), Vector3(0.0, 0.82, 0.0), 0.015)
	f.paint(&"dark_steel").drum(0.34, 0.33, 0.04, Vector3(0.0, 0.85, 0.4), Vector3.ZERO, 28)
	for side: float in [-1.0, 1.0]:
		f.paint(&"teal").plate(PackedVector2Array([Vector2(-0.5, 0.0), Vector2(0.12, 0.0), Vector2(-0.08, 0.82), Vector2(-0.32, 0.82)]), 0.09, Vector3(side * 0.42, 0.85, 0.0), 0.015, Vector3(0.0, -90.0, 0.0))
		f.paint(&"iron").drum(0.11, 0.11, 0.07, Vector3(side * 0.42 + 0.035 + side * 0.05, 1.6, -0.2), Vector3(0.0, 0.0, 90.0), 16)
	# The guard over the back of the wheel.
	f.paint(&"yellow")
	for i: int in 9:
		var a: float = deg_to_rad(-8.0 + i * 20.0)
		f.box(Vector3(0.5, 0.215, 0.03), Vector3(0.0, 1.6 + sin(a) * 0.6, -0.2 - cos(a) * 0.6), 0.006, Vector3(rad_to_deg(a), 0.0, 0.0))
	# Motor, drive belt, water bottle with its hose, and a lamp on a stalk.
	f.paint(&"iron").drum(0.13, 0.13, 0.32, Vector3(-0.3, 0.99, -0.52), Vector3(0.0, 0.0, 90.0), 16)
	f.paint(&"blue").drum(0.085, 0.085, 0.3, Vector3(0.56, 0.855, 0.5)).drum(0.085, 0.03, 0.06, Vector3(0.56, 1.15, 0.5))
	f.paint(&"rubber").tube(MeshForge.curve(PackedVector3Array([Vector3(0.56, 1.2, 0.5), Vector3(0.55, 1.36, 0.45), Vector3(0.4, 1.4, 0.4), Vector3(0.24, 1.33, 0.34)])), 0.014)
	f.paint(&"iron").tube(MeshForge.curve(PackedVector3Array([Vector3(-0.58, 0.85, 0.56), Vector3(-0.6, 1.25, 0.6), Vector3(-0.46, 1.5, 0.56)])), 0.014)
	f.drum(0.05, 0.09, 0.09, Vector3(-0.45, 1.53, 0.56), Vector3(0.0, 0.0, -150.0), 14)
	f.paint(&"warm_glow").ball(Vector3.ONE * 0.09, Vector3(-0.415, 1.46, 0.56), 10)


# Stacked felt discs on a steel hub, turning round the x axis.
static func _wheel(f: MeshForge) -> void:
	var across: Vector3 = Vector3(0.0, 0.0, 90.0)
	f.paint(&"felt")
	for i: int in 4:
		f.drum(0.5, 0.5, 0.085, Vector3(0.17 - i * 0.085, 0.0, 0.0), across, 28, 0.02)
	f.paint(&"dark_steel").drum(0.2, 0.2, 0.4, Vector3(0.2, 0.0, 0.0), across, 20)
	f.paint(&"steel").drum(0.05, 0.05, 1.12, Vector3(0.56, 0.0, 0.0), across)
	for side: float in [-1.0, 1.0]:
		for i: int in 5:  # bolts, which show that it turns
			var a: float = TAU * i / 5.0
			f.drum(0.026, 0.026, 0.03, Vector3(side * 0.2 + 0.015, sin(a) * 0.14, cos(a) * 0.14), across, 6)
			f.paint(&"teal").box(Vector3(0.012, 0.2, 0.07), Vector3(side * 0.174, sin(a) * 0.32, cos(a) * 0.32), 0.0, Vector3(90.0 - rad_to_deg(a), 0.0, 0.0))
			f.paint(&"steel")
