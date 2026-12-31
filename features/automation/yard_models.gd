extends RefCounted
## Builds the machines a conveyor line starts and ends at, for
## AutomationModels: Hopper, Block Compactor and Trading Chute. Looks only.

const Parts: GDScript = preload("res://features/automation/machine_parts.gd")
const GAUGE_FOOT: Vector3 = Vector3(0.0, 1.88, 1.0)
const GAUGE_LENGTH: float = 0.6
const GAUGE_LEAN: float = 32.0


## See AutomationModels.hopper().
static func hopper() -> Node3D:
	var root: Node3D = Node3D.new()
	MeshForge.show(root, MeshForge.kept("hopper", MeshForge.MACHINE, _hopper))
	var fill: MeshInstance3D = MeshForge.show(root, MeshForge.kept("hopper_ice", MeshForge.MOVING_PART, _ice_heap), "Fill", Vector3(0.0, 2.1, 0.0))
	fill.material_override = AutomationModels.material("ice_heap")
	var gauge: MeshInstance3D = MeshForge.show(root, MeshForge.kept("hopper_gauge", MeshForge.MOVING_PART, _gauge_bar), "Gauge", GAUGE_FOOT)
	gauge.rotation_degrees.x = GAUGE_LEAN
	return root


## See AutomationModels.compactor().
static func compactor() -> Node3D:
	var root: Node3D = Node3D.new()
	MeshForge.show(root, MeshForge.kept("compactor", MeshForge.MACHINE, _compactor))
	MeshForge.show(root, MeshForge.kept("compactor_plate", MeshForge.MOVING_PART, _ram), "Plate", Vector3(0.0, AutomationModels.PLATE_UP, 0.0))
	return root


## See AutomationModels.chute().
static func chute() -> Node3D:
	var root: Node3D = Node3D.new()
	MeshForge.show(root, MeshForge.kept("chute", MeshForge.MACHINE, _chute))
	return root


static func _hopper(f: MeshForge) -> void:
	var corners: Array[Vector2] = [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]
	for i: int in 4:
		var c: Vector2 = corners[i]
		var n: Vector2 = corners[(i + 1) % 4]
		Parts.call(&"leg", f, Vector3(c.x * 0.78, 0.0, c.y * 0.78), Vector3(c.x * 0.62, 2.05, c.y * 0.62), 0.06, &"dark_steel")
		f.paint(&"steel").rod(Vector3(c.x * 0.74, 0.5, c.y * 0.74), Vector3(n.x * 0.68, 1.25, n.y * 0.68), 0.022, -1.0, 6)
		f.rod(Vector3(n.x * 0.74, 0.5, n.y * 0.74), Vector3(c.x * 0.68, 1.25, c.y * 0.68), 0.022, -1.0, 6)
		f.paint(&"dark_steel").rod(Vector3(c.x * 0.67, 1.4, c.y * 0.67), Vector3(n.x * 0.67, 1.4, n.y * 0.67), 0.035, -1.0, 8)
	# The funnel: outside up to the rim, then down the inside.
	f.paint(&"blue").lathe(PackedVector2Array([Vector2(0.36, 1.42), Vector2(0.42, 1.58), Vector2(1.18, 2.42), Vector2(1.2, 2.56), Vector2(1.14, 2.56), Vector2(1.12, 2.44),
			Vector2(0.37, 1.62), Vector2(0.0, 1.6)]), Vector3.ZERO, Vector3.ZERO, 28)
	f.paint(&"steel").ring(1.2, 0.045, Vector3(0.0, 2.555, 0.0), Vector3.ZERO, 32)
	f.ring(0.83, 0.03, Vector3(0.0, 2.02, 0.0), Vector3.ZERO, 28)
	f.paint(&"blue")
	for i: int in 8:  # ribs up the outside
		f.at(Vector3.ZERO, Vector3(0.0, 22.5 + i * 45.0, 0.0))
		f.plate(PackedVector2Array([Vector2(0.44, 1.56), Vector2(1.17, 2.37), Vector2(1.22, 2.5), Vector2(1.2, 2.32), Vector2(0.52, 1.56)]), 0.03, Vector3.ZERO, 0.004)
	f.at()
	# The spout the ice slides out of, onto a belt.
	f.paint(&"steel").box(Vector3(0.6, 0.05, 1.15), Vector3(0.0, 1.03, 0.6), 0.01, Vector3(28.0, 0.0, 0.0))
	for x: float in [-1.0, 1.0]:
		f.paint(&"blue").box(Vector3(0.04, 0.26, 1.15), Vector3(x * 0.3, 1.14, 0.6), 0.01, Vector3(28.0, 0.0, 0.0))
	f.paint(&"blue").drum(0.36, 0.4, 0.2, Vector3(0.0, 1.26, 0.0), Vector3.ZERO, 20)
	Parts.call(&"stripes", f, 0.62, 0.07, Vector3(0.0, 0.97, 1.13), 0.0)
	# The holder of the gauge that shows how full it is (the bar is "Gauge").
	f.at(GAUGE_FOOT, Vector3(GAUGE_LEAN, 0.0, 0.0))
	f.paint(&"iron").box(Vector3(0.24, GAUGE_LENGTH + 0.12, 0.05), Vector3(0.0, GAUGE_LENGTH * 0.5, -0.045), 0.015)
	f.paint(&"dial")
	for i: int in 5:
		f.box(Vector3(0.04, 0.014, 0.01), Vector3(0.09, GAUGE_LENGTH * i / 4.0, -0.018), 0.0)
	f.paint(&"iron").box(Vector3(0.06, 0.06, 0.3), Vector3(0.0, 0.1, -0.16), 0.01).box(Vector3(0.06, 0.06, 0.3), Vector3(0.0, 0.5, -0.16), 0.01)
	f.at()


# Stands on its foot, so the view only has to stretch it.
static func _gauge_bar(f: MeshForge) -> void:
	f.paint(&"cyan_glow").box(Vector3(0.09, GAUGE_LENGTH, 0.02), Vector3(-0.02, GAUGE_LENGTH * 0.5, -0.012), 0.004)


# 1 m tall round its middle, wider at the top like the funnel; the view
# scales it. Lumps of ice stick out of the top.
static func _ice_heap(f: MeshForge) -> void:
	f.paint(&"white").lathe(PackedVector2Array([Vector2(0.3, -0.5), Vector2(1.06, 0.36), Vector2(0.75, 0.44), Vector2(0.0, 0.5)]), Vector3.ZERO, Vector3.ZERO, 20)
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	random.seed = 7
	for i: int in 34:
		var r: float = sqrt((i + 0.5) / 34.0) * 0.93
		var a: float = i * 2.4
		var size: float = random.randf_range(0.17, 0.32)
		f.box(Vector3(size, size * 0.8, size * 0.9), Vector3(sin(a) * r, 0.47 - r * 0.12, cos(a) * r), size * 0.12,
				Vector3(random.randf_range(-35.0, 35.0), random.randf_range(0.0, 90.0), random.randf_range(-35.0, 35.0)))


static func _compactor(f: MeshForge) -> void:
	var top: float = AutomationModels.COMPACTOR_SIZE.y
	f.paint(&"iron").box(Vector3(1.44, 0.12, 1.44), Vector3(0.0, 0.06, 0.0), 0.02)
	f.paint(&"red").box(Vector3(1.32, top - 0.16, 1.32), Vector3(0.0, top * 0.5 + 0.02, 0.0), 0.05)
	f.paint(&"dark_steel").box(Vector3(1.42, 0.1, 1.42), Vector3(0.0, top - 0.04, 0.0), 0.02)
	Parts.call(&"ports", f, 0.655, [1, 2, 3] as Array[int])
	for side: int in 4:
		var a: float = side * 90.0
		Parts.call(&"stripes", f, 1.2, 0.08, Basis(Vector3.UP, deg_to_rad(a)) * Vector3(0.0, 1.13, 0.665), a)
	# The mould with a block in it, four posts and the crown.
	f.paint(&"steel")
	for i: int in 4:
		f.at(Vector3.ZERO, Vector3(0.0, 90.0 * i, 0.0))
		f.box(Vector3(0.9, 0.12, 0.07), Vector3(0.0, top + 0.06, 0.42), 0.015)
	f.at()
	f.tint(Color(0.55, 0.84, 1.0)).box(Vector3(0.74, 0.12, 0.74), Vector3(0.0, top + 0.04, 0.0), 0.02)
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			f.paint(&"steel").drum(0.055, 0.055, 1.05, Vector3(x * 0.57, top, z * 0.57))
			f.paint(&"iron").drum(0.09, 0.09, 0.06, Vector3(x * 0.57, top, z * 0.57), Vector3.ZERO, 6)
			f.drum(0.085, 0.075, 0.08, Vector3(x * 0.57, 2.52, z * 0.57), Vector3.ZERO, 6)
	f.paint(&"red").box(Vector3(1.38, 0.24, 1.38), Vector3(0.0, 2.4, 0.0), 0.05)
	f.paint(&"dark_steel").drum(0.24, 0.24, 0.3, Vector3(0.0, 2.1, 0.0), Vector3.ZERO, 20).drum(0.2, 0.17, 0.2, Vector3(0.0, 2.5, 0.0), Vector3.ZERO, 20)
	f.paint(&"rubber").tube(MeshForge.curve(PackedVector3Array([Vector3(0.0, 2.64, 0.0), Vector3(0.1, 2.76, -0.1), Vector3(0.4, 2.62, -0.5), Vector3(0.44, 2.2, -0.76), Vector3(0.44, 1.5, -0.74), Vector3(0.44, 1.15, -0.66)])), 0.032)
	# Front: the way out for the blocks, a roller tray, dial and buttons.
	f.paint(&"iron").box(Vector3(0.84, 0.66, 0.04), Vector3(0.0, 0.7, 0.655), 0.01)
	f.paint(&"rubber")
	for i: int in 7:
		f.box(Vector3(0.106, 0.42, 0.014), Vector3((i - 3) * 0.113, 0.8, 0.685 + (i % 2) * 0.012), 0.003)
	f.paint(&"dark_steel")
	for x: float in [-1.0, 1.0]:
		f.box(Vector3(0.05, 0.12, 0.86), Vector3(x * 0.44, 0.35, 1.08), 0.01)
		f.rod(Vector3(x * 0.44, 0.0, 1.42), Vector3(x * 0.44, 0.33, 1.42), 0.028, -1.0, 8)
	f.paint(&"steel")
	for i: int in 7:
		f.rod(Vector3(-0.42, 0.355, 0.75 + i * 0.115), Vector3(0.42, 0.355, 0.75 + i * 0.115), 0.036)
	Parts.call(&"gauge", f, 0.075, Vector3(0.54, 0.86, 0.655))
	f.paint(&"green_glow").ball(Vector3(0.06, 0.06, 0.04), Vector3(0.54, 0.7, 0.662), 10)
	f.paint(&"red_glow").ball(Vector3(0.06, 0.06, 0.04), Vector3(0.54, 0.61, 0.662), 10)


# The press plate and the polished ram it hangs from.
static func _ram(f: MeshForge) -> void:
	f.paint(&"dark_steel").box(Vector3(0.96, 0.13, 0.96), Vector3(0.0, 0.0, 0.0), 0.025)
	f.paint(&"steel").box(Vector3(0.72, 0.07, 0.72), Vector3(0.0, -0.09, 0.0), 0.015)
	f.drum(0.12, 0.12, 0.6, Vector3(0.0, 0.05, 0.0), Vector3.ZERO, 20)
	f.paint(&"iron").drum(0.19, 0.17, 0.06, Vector3(0.0, 0.06, 0.0), Vector3.ZERO, 20)


static func _chute(f: MeshForge) -> void:
	var size: Vector3 = AutomationModels.CHUTE_SIZE
	f.paint(&"iron").box(Vector3(1.34, 0.1, 1.34), Vector3(0.0, 0.05, 0.0), 0.02)
	f.paint(&"green").box(Vector3(1.24, size.y - 0.1, 1.24), Vector3(0.0, size.y * 0.5 + 0.03, 0.0), 0.05)
	for i: int in 4:
		f.at(Vector3.ZERO, Vector3(0.0, 45.0 + 90.0 * i, 0.0))
		f.paint(&"brass").box(Vector3(0.12, size.y - 0.08, 0.05), Vector3(0.0, size.y * 0.5 + 0.03, 0.835), 0.012)
	f.at()
	f.paint(&"brass").box(Vector3(1.34, 0.09, 1.34), Vector3(0.0, size.y, 0.0), 0.02)
	Parts.call(&"ports", f, 0.615, [1, 2, 3] as Array[int])
	f.paint(&"steel").lathe(PackedVector2Array([Vector2(0.4, 1.12), Vector2(0.74, 1.62), Vector2(0.74, 1.7), Vector2(0.68, 1.7), Vector2(0.68, 1.64), Vector2(0.34, 1.16), Vector2(0.0, 1.15)]), Vector3.ZERO, Vector3.ZERO, 26)
	f.paint(&"brass").ring(0.72, 0.035, Vector3(0.0, 1.7, 0.0), Vector3.ZERO, 28)
	# The coin: a milled rim and a bear's paw.
	f.drum(0.35, 0.35, 0.06, Vector3(0.0, 0.6, 0.61), Vector3(90.0, 0.0, 0.0), 32)
	f.ring(0.32, 0.024, Vector3(0.0, 0.6, 0.67), Vector3(90.0, 0.0, 0.0), 32)
	f.paint(&"green").ball(Vector3(0.24, 0.19, 0.06), Vector3(0.0, 0.53, 0.67))
	for x: float in [-1.5, -0.5, 0.5, 1.5]:
		f.ball(Vector3(0.075, 0.095, 0.05), Vector3(x * 0.095, 0.71 - absf(x) * 0.035, 0.67), 10)
	# The flag you can see from across the yard.
	f.paint(&"steel").rod(Vector3(0.55, size.y, -0.55), Vector3(0.55, 2.28, -0.55), 0.022)
	f.paint(&"brass").ball(Vector3.ONE * 0.08, Vector3(0.55, 2.31, -0.55), 10)
	f.tint(Color(0.98, 0.72, 0.12))
	for i: int in 6:  # it ripples
		f.box(Vector3(0.092, 0.28 - i * 0.012, 0.012), Vector3(0.61 + i * 0.086, 2.1, -0.55 + sin(i * 1.1) * 0.022), 0.0, Vector3(0.0, cos(i * 1.1) * -16.0, 0.0))
