extends RefCounted
## Builds one conveyor belt for AutomationModels: the rubber belt on its
## rollers, steel rails, braced legs, and the arrows. Looks only.

const Parts: GDScript = preload("res://features/automation/machine_parts.gd")
const ROLLER: float = 0.055


## See AutomationModels.belt().
static func belt(from: Vector3, to: Vector3, live: bool, speed: float) -> Node3D:
	var root: Node3D = Node3D.new()
	var flat: Vector3 = Vector3(to.x - from.x, 0.0, to.z - from.z)
	var length: float = snappedf(flat.length(), 0.01)
	root.basis = Basis.looking_at(flat.normalized(), Vector3.UP) if length > 0.01 else Basis.IDENTITY
	MeshForge.show(root, MeshForge.kept("belt_%.2f" % length, MeshForge.MACHINE, _frame.bind(length)))
	MeshForge.show(root, MeshForge.kept("belt_rubber_%.2f" % length, MeshForge.MOVING_PART, _rubber.bind(length)), "Rubber")
	var arrows: BeltArrows = BeltArrows.new()
	arrows.name = "Arrows"
	arrows.position = Vector3(0.0, AutomationModels.BELT_HEIGHT + 0.05, 0.0)
	root.add_child(arrows)
	arrows.setup(length, AutomationModels.material("arrow_live" if live else "arrow_idle"), speed if live else 0.0)
	return root


# No snow on this part: the ice riding on it keeps it clean.
static func _rubber(f: MeshForge, length: float) -> void:
	var wide: float = AutomationModels.BELT_WIDTH
	var top: float = AutomationModels.BELT_HEIGHT + 0.04
	f.paint(&"rubber")
	for y: float in [top - 0.0125, top - ROLLER * 2.0 - 0.0375]:
		f.box(Vector3(wide - 0.03, 0.025, maxf(length - ROLLER * 2.0, 0.05)), Vector3(0.0, y, -length * 0.5), 0.0)
	for z: float in [ROLLER + 0.02, length - ROLLER - 0.02]:  # the belt going round the end rollers
		f.drum(ROLLER + 0.025, ROLLER + 0.025, wide - 0.03, Vector3((wide - 0.03) * 0.5, top - ROLLER - 0.025, -z), Vector3(0.0, 0.0, 90.0), 16, 0.0)


static func _frame(f: MeshForge, length: float) -> void:
	var half: float = AutomationModels.BELT_WIDTH * 0.5
	var y: float = AutomationModels.BELT_HEIGHT
	for side: float in [-1.0, 1.0]:
		var x: float = side * (half + 0.03)
		f.paint(&"steel").box(Vector3(0.022, 0.15, length), Vector3(x, y + 0.02, -length * 0.5), 0.004)
		for edge: float in [-1.0, 1.0]:  # the lips that make it a channel
			f.box(Vector3(0.05, 0.016, length), Vector3(x + side * 0.018, y + 0.02 + edge * 0.075, -length * 0.5), 0.003)
		f.paint(&"yellow")
		for z: float in [0.05, length - 0.05]:
			f.box(Vector3(0.056, 0.17, 0.1), Vector3(x + side * 0.014, y + 0.02, -z), 0.01)
		f.paint(&"iron")
		for z: float in [ROLLER + 0.02, length - ROLLER - 0.02]:
			f.drum(0.026, 0.026, 0.02, Vector3(x + side * 0.06 + 0.01, y + 0.0, -z), Vector3(0.0, 0.0, 90.0), 6)
	f.paint(&"dark_steel")
	var rollers: int = maxi(1, roundi(length / 0.5) - 1)
	for i: int in rollers:
		var z: float = length * (i + 1) / (rollers + 1)
		f.rod(Vector3(-half, y - 0.045, -z), Vector3(half, y - 0.045, -z), 0.026, -1.0, 8)
	var legs: int = maxi(2, ceili(length / 2.0) + 1)
	for i: int in legs:
		var z: float = lerpf(0.16, length - 0.16, float(i) / (legs - 1))
		for side: float in [-1.0, 1.0]:
			Parts.call(&"leg", f, Vector3(side * (half + 0.09), 0.0, -z), Vector3(side * (half + 0.03), y - 0.03, -z), 0.024, &"steel")
		f.paint(&"iron").rod(Vector3(-half - 0.06, 0.16, -z), Vector3(half + 0.06, 0.16, -z), 0.015, -1.0, 6)
	if length > 1.2:  # the motor that drives it
		var at: Vector3 = Vector3(half + 0.13, y - 0.13, -length + 0.42)
		f.paint(&"blue").drum(0.075, 0.075, 0.24, at + Vector3(0.0, 0.0, 0.12), Vector3(-90.0, 0.0, 0.0), 14)
		f.paint(&"iron").box(Vector3(0.1, 0.14, 0.1), at + Vector3(-0.01, 0.02, -0.17), 0.012)
