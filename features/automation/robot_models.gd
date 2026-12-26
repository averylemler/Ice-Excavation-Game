extends RefCounted
## Builds the Ice Robot and its tripod for AutomationModels. Looks only.

const Parts: GDScript = preload("res://features/automation/machine_parts.gd")
const APEX: float = 1.9  # where the tripod's legs meet; the cable hangs from here


## See AutomationModels.robot().
static func robot(bore_radius: float) -> Node3D:
	var root: Node3D = Node3D.new()
	MeshForge.show(root, MeshForge.kept("robot_%.2f" % bore_radius, MeshForge.MACHINE, _body.bind(bore_radius)))
	MeshForge.show(root, MeshForge.kept("robot_drill", MeshForge.MOVING_PART, _drill), "Drill")
	MeshForge.show(root, MeshForge.kept("robot_cannon", MeshForge.MOVING_PART, _cannon), "Barrel", Vector3(0.0, 1.25, 0.0))
	var light: OmniLight3D = OmniLight3D.new()
	light.light_color = Color(1.0, 0.85, 0.55)
	light.omni_range = 5.0
	light.light_energy = 1.5
	light.shadow_enabled = false
	light.position = Vector3(0.0, 0.85, 0.55)
	root.add_child(light)
	return root


## See AutomationModels.tripod().
static func tripod() -> Node3D:
	var root: Node3D = Node3D.new()
	MeshForge.show(root, MeshForge.kept("robot_tripod", MeshForge.MACHINE, _tripod))
	return root


static func _body(f: MeshForge, reach: float) -> void:
	f.paint(&"dark_steel").drum(0.4, 0.42, 0.1, Vector3(0.0, 0.46, 0.0), Vector3.ZERO, 24)
	f.paint(&"yellow").box(Vector3(0.84, 0.46, 0.84), Vector3(0.0, 0.79, 0.0), 0.07)
	f.paint(&"iron").box(Vector3(0.9, 0.06, 0.9), Vector3(0.0, 0.565, 0.0), 0.02).box(Vector3(0.9, 0.07, 0.9), Vector3(0.0, 1.045, 0.0), 0.02)
	for i: int in 4:
		# Corner guards, then a brace with a piston and a spiked pad on the bore wall.
		f.at(Vector3.ZERO, Vector3(0.0, 45.0 + 90.0 * i, 0.0))
		f.paint(&"iron").box(Vector3(0.13, 0.46, 0.05), Vector3(0.0, 0.8, 0.555), 0.012)
		f.box(Vector3(0.15, 0.16, 0.12), Vector3(0.0, 0.66, 0.53), 0.02)
		var pad: float = reach - 0.03
		f.paint(&"yellow").rod(Vector3(0.0, 0.66, 0.5), Vector3(0.0, 0.66, lerpf(0.56, pad, 0.55)), 0.045)
		f.paint(&"steel").rod(Vector3(0.0, 0.66, 0.55), Vector3(0.0, 0.66, pad), 0.026)
		f.paint(&"rubber").box(Vector3(0.2, 0.26, 0.045), Vector3(0.0, 0.66, pad), 0.012)
	f.at()
	# The face: a dark panel with two round lamps, like eyes.
	f.paint(&"iron").box(Vector3(0.62, 0.24, 0.04), Vector3(0.0, 0.87, 0.425), 0.03)
	for x: float in [-1.0, 1.0]:
		f.paint(&"steel").ring(0.08, 0.016, Vector3(x * 0.16, 0.875, 0.45), Vector3(90.0, 0.0, 0.0))
		f.paint(&"warm_glow").ball(Vector3(0.14, 0.14, 0.06), Vector3(x * 0.16, 0.875, 0.447))
	Parts.call(&"stripes", f, 0.6, 0.075, Vector3(0.0, 0.67, 0.425), 0.0)
	Parts.call(&"stripes", f, 0.6, 0.075, Vector3(0.0, 0.67, -0.425), 180.0)
	# Sides: a bolted hatch with cooling slots. Back: a bin hatch and gauge.
	for turned: float in [90.0, -90.0]:
		f.at(Vector3.ZERO, Vector3(0.0, turned, 0.0))
		f.paint(&"dark_steel").box(Vector3(0.44, 0.28, 0.025), Vector3(0.0, 0.82, 0.42), 0.01)
		f.paint(&"plastic")
		for i: int in 5:
			f.box(Vector3(0.3, 0.018, 0.015), Vector3(0.0, 0.74 + i * 0.04, 0.434), 0.004)
		f.paint(&"steel")
		Parts.call(&"bolts", f, PackedVector3Array([Vector3(-0.19, 0.93, 0.43), Vector3(0.19, 0.93, 0.43), Vector3(-0.19, 0.71, 0.43), Vector3(0.19, 0.71, 0.43)]), 0.018, Vector3(90.0, 0.0, 0.0))
	f.at(Vector3.ZERO, Vector3(0.0, 180.0, 0.0))
	f.paint(&"dark_steel").box(Vector3(0.36, 0.24, 0.03), Vector3(-0.1, 0.87, 0.42), 0.012)
	f.paint(&"steel").tube(PackedVector3Array([Vector3(-0.2, 0.8, 0.43), Vector3(-0.2, 0.8, 0.47), Vector3(0.0, 0.8, 0.47), Vector3(0.0, 0.8, 0.43)]), 0.01)
	Parts.call(&"gauge", f, 0.065, Vector3(0.23, 0.87, 0.415))
	f.at()
	# On top: the ring the cannon turns on, the exhaust and a hose.
	f.paint(&"dark_steel").drum(0.24, 0.2, 0.09, Vector3(0.0, 1.075, 0.0), Vector3.ZERO, 24)
	f.paint(&"iron").tube(PackedVector3Array([Vector3(0.33, 1.05, -0.33), Vector3(0.33, 1.26, -0.33), Vector3(0.35, 1.31, -0.36)]), 0.035, 10)
	f.paint(&"rubber").tube(MeshForge.curve(PackedVector3Array([Vector3(-0.34, 1.06, -0.3), Vector3(-0.32, 1.17, -0.24), Vector3(-0.22, 1.18, -0.08), Vector3(-0.16, 1.11, 0.0)])), 0.024)


static func _drill(f: MeshForge) -> void:
	f.paint(&"steel").lathe(PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.05, 0.05), Vector2(0.3, 0.4), Vector2(0.34, 0.47)]), Vector3.ZERO, Vector3.ZERO, 20)
	f.paint(&"dark_steel").thread(0.02, 0.09, 0.4, 0.4, 2.5, 0.03, Vector3(0.0, 0.05, 0.0))
	f.paint(&"brass")
	for i: int in 9:  # teeth down the cutting edge
		var t: float = i / 9.0
		var a: float = TAU * 2.5 * t
		var r: float = lerpf(0.09, 0.4, t)
		f.ball(Vector3.ONE * 0.055, Vector3(sin(a) * r, 0.065 + 0.4 * t, cos(a) * r), 8)


# The ice cannon; it points along -Z.
static func _cannon(f: MeshForge) -> void:
	var ahead: Vector3 = Vector3(-90.0, 0.0, 0.0)
	f.paint(&"dark_steel").ball(Vector3(0.36, 0.34, 0.36), Vector3.ZERO, 18)
	f.paint(&"yellow").drum(0.165, 0.15, 0.26, Vector3(0.0, 0.0, -0.08), ahead, 20)
	f.paint(&"steel").lathe(PackedVector2Array([Vector2(0.115, 0.3), Vector2(0.115, 0.66), Vector2(0.15, 0.7), Vector2(0.15, 0.8), Vector2(0.115, 0.8), Vector2(0.1, 0.6), Vector2(0.0, 0.6)]), Vector3.ZERO, ahead, 20)
	f.paint(&"iron")
	for z: float in [0.36, 0.44, 0.52]:
		f.ring(0.122, 0.016, Vector3(0.0, 0.0, -z), ahead)
	f.paint(&"cyan_glow").ring(0.152, 0.012, Vector3(0.0, 0.0, -0.75), ahead)
	for x: float in [-1.0, 1.0]:  # the pistons that push
		f.paint(&"iron").rod(Vector3(x * 0.17, 0.0, 0.1), Vector3(x * 0.17, 0.0, -0.25), 0.032)
		f.paint(&"steel").rod(Vector3(x * 0.17, 0.0, -0.25), Vector3(x * 0.14, 0.0, -0.68), 0.016)


static func _tripod(f: MeshForge) -> void:
	var apex: Vector3 = Vector3(0.0, APEX, 0.0)
	var knees: PackedVector3Array = PackedVector3Array()
	for i: int in 3:
		var a: float = TAU * i / 3.0
		var foot: Vector3 = Vector3(cos(a) * 1.1, 0.0, sin(a) * 1.1)
		knees.append(foot.lerp(apex, 0.3))
		f.paint(&"yellow").rod(foot.lerp(apex, 0.42), apex, 0.05, 0.045)
		f.paint(&"steel").rod(foot, foot.lerp(apex, 0.5), 0.032)  # slides out of the upper leg
		f.paint(&"iron").rod(foot.lerp(apex, 0.4), foot.lerp(apex, 0.45), 0.064)
		f.box(Vector3(0.24, 0.04, 0.24), foot + Vector3(0.0, 0.02, 0.0), 0.01, Vector3(0.0, -rad_to_deg(a), 0.0))
		f.paint(&"plastic").rod(foot.lerp(apex, 0.62), foot.lerp(apex, 0.68), 0.053).rod(foot.lerp(apex, 0.74), foot.lerp(apex, 0.8), 0.052)
	f.paint(&"iron")
	for i: int in 3:
		f.rod(knees[i], knees[(i + 1) % 3], 0.014, -1.0, 6)
	# The head: a cap, the pulley the cable runs over, and the beacon.
	f.paint(&"iron").drum(0.13, 0.1, 0.12, apex + Vector3(0.0, -0.06, 0.0), Vector3.ZERO, 12)
	f.paint(&"steel").lathe(PackedVector2Array([Vector2(0.075, -0.025), Vector2(0.075, -0.018), Vector2(0.055, 0.0), Vector2(0.075, 0.018), Vector2(0.075, 0.025)]), apex + Vector3(0.0, -0.13, 0.0), Vector3(90.0, 0.0, 0.0))
	f.paint(&"warm_glow").lathe(PackedVector2Array([Vector2(0.075, 0.0), Vector2(0.075, 0.08), Vector2(0.05, 0.12), Vector2(0.0, 0.135)]), apex + Vector3(0.0, 0.055, 0.0))
	f.paint(&"iron")
	for i: int in 4:
		var side: Vector3 = Vector3(sin(TAU * i / 4.0), 0.0, cos(TAU * i / 4.0)) * 0.088
		f.tube(PackedVector3Array([apex + side + Vector3(0.0, 0.05, 0.0), apex + side + Vector3(0.0, 0.14, 0.0), apex + Vector3(0.0, 0.205, 0.0)]), 0.007, 6)
	# The winch, hung on the leg toward +x.
	var spot: Vector3 = Vector3(1.1, 0.0, 0.0).lerp(apex, 0.52)
	f.paint(&"red").box(Vector3(0.16, 0.2, 0.3), spot + Vector3(0.08, 0.02, 0.0), 0.02, Vector3(0.0, 0.0, 30.0))
	f.paint(&"steel").drum(0.085, 0.085, 0.36, spot + Vector3(0.12, 0.06, -0.18), Vector3(90.0, 0.0, 0.0))
	f.paint(&"rubber").tube(PackedVector3Array([spot + Vector3(0.12, 0.06, 0.2), spot + Vector3(0.12, 0.06, 0.24), spot + Vector3(0.24, 0.14, 0.24), spot + Vector3(0.24, 0.14, 0.32)]), 0.014)
