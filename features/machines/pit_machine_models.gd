class_name PitMachineModels
## The machines MachineView shows, built with MeshForge: the hand-cranked ice
## compactor, and the crane and bucket of the bucket lift.
## Looks only. Must NOT contain game rules.


## The ice compactor, standing on its origin (also its blueprint).
static func ice_compactor() -> Node3D:
	var root: Node3D = Node3D.new()
	MeshForge.show(root, MeshForge.kept("ice_compactor", MeshForge.MACHINE, _ice_compactor))
	return root


## The lift's crane on its own (dev tools). The rope hangs over the origin.
static func crane() -> Node3D:
	var root: Node3D = Node3D.new()
	MeshForge.show(root, crane_mesh())
	return root


## The lift's bucket on its own (dev tools), its middle at the origin.
static func bucket() -> Node3D:
	var root: Node3D = Node3D.new()
	MeshForge.show(root, bucket_mesh())
	return root


## The crane: its mast stands beside the rope, which hangs over the origin.
static func crane_mesh() -> ArrayMesh:
	return MeshForge.kept("lift_crane", MeshForge.MACHINE, _crane)


## The bucket, its middle at the origin.
static func bucket_mesh() -> ArrayMesh:
	return MeshForge.kept("lift_bucket", MeshForge.MACHINE, _bucket)


# A squat steel press: open at the front, with a screw and a hand wheel.
static func _ice_compactor(f: MeshForge) -> void:
	f.paint(&"iron")
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			f.box(Vector3(0.14, 0.08, 0.14), Vector3(x * 0.32, 0.04, z * 0.32), 0.015)
	f.paint(&"yellow").box(Vector3(0.78, 0.7, 0.78), Vector3(0.0, 0.42, 0.0), 0.05)
	f.paint(&"iron").box(Vector3(0.82, 0.07, 0.82), Vector3(0.0, 0.79, 0.0), 0.02).box(Vector3(0.82, 0.07, 0.82), Vector3(0.0, 0.11, 0.0), 0.02)
	# The window onto the ice being squashed.
	f.paint(&"dark_steel").box(Vector3(0.56, 0.42, 0.05), Vector3(0.0, 0.46, 0.385), 0.015)
	f.paint(&"plastic").box(Vector3(0.46, 0.32, 0.02), Vector3(0.0, 0.46, 0.405), 0.0)
	f.tint(Color(0.6, 0.86, 1.0))
	for i: int in 3:
		f.box(Vector3(0.42, 0.075, 0.02), Vector3(0.0, 0.345 + i * 0.082, 0.415), 0.008)
	f.paint(&"steel")
	for x: float in [-0.14, 0.0, 0.14]:
		f.rod(Vector3(x, 0.28, 0.43), Vector3(x, 0.64, 0.43), 0.011, -1.0, 6)
	for turned: float in [90.0, -90.0]:
		f.at(Vector3.ZERO, Vector3(0.0, turned, 0.0))
		f.paint(&"plastic")
		for i: int in 5:
			f.box(Vector3(0.4, 0.02, 0.015), Vector3(0.0, 0.34 + i * 0.055, 0.388), 0.004)
	f.at()
	# The screw through its yoke, and the wheel you turn.
	f.paint(&"dark_steel")
	for x: float in [-1.0, 1.0]:
		f.box(Vector3(0.08, 0.22, 0.14), Vector3(x * 0.27, 0.93, 0.0), 0.015)
	f.box(Vector3(0.64, 0.08, 0.16), Vector3(0.0, 1.04, 0.0), 0.02)
	f.paint(&"steel").drum(0.036, 0.036, 0.42, Vector3(0.0, 0.8, 0.0)).thread(0.03, 0.046, 0.046, 0.2, 5.0, 0.012, Vector3(0.0, 0.82, 0.0))
	f.drum(0.17, 0.15, 0.05, Vector3(0.0, 0.82, 0.0), Vector3.ZERO, 20)
	f.paint(&"red").ring(0.21, 0.02, Vector3(0.0, 1.2, 0.0), Vector3.ZERO, 24)
	for i: int in 3:
		var a: float = PI * i / 3.0
		f.rod(Vector3(sin(a), 0.0, cos(a)) * 0.21 + Vector3(0.0, 1.2, 0.0), Vector3(sin(a), 0.0, cos(a)) * -0.21 + Vector3(0.0, 1.2, 0.0), 0.012, -1.0, 6)
	f.paint(&"iron").drum(0.05, 0.045, 0.06, Vector3(0.0, 1.17, 0.0), Vector3.ZERO, 6)
	f.paint(&"rubber").drum(0.022, 0.026, 0.1, Vector3(0.0, 1.2, 0.21))


# A lattice mast with a braced arm, a pulley over the rope and a winch.
static func _crane(f: MeshForge) -> void:
	var top: float = MachineView.CRANE_HEIGHT
	var mast: float = -1.4
	f.paint(&"iron").box(Vector3(0.7, 0.08, 0.7), Vector3(mast, 0.04, 0.0), 0.015)
	f.paint(&"yellow")
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			f.box(Vector3(0.05, top + 0.1, 0.05), Vector3(mast + x * 0.13, top * 0.5 + 0.05, z * 0.13), 0.008)
			f.rod(Vector3(mast + x * 0.32, 0.08, z * 0.32), Vector3(mast + x * 0.13, 0.7, z * 0.13), 0.02, -1.0, 6)
	f.paint(&"dark_steel")
	var bays: int = 8
	for i: int in bays:
		var low: float = 0.1 + (top - 0.1) * i / bays
		var high: float = 0.1 + (top - 0.1) * (i + 1) / bays
		var way: float = 1.0 if i % 2 == 0 else -1.0
		for side: float in [-1.0, 1.0]:
			f.rod(Vector3(mast - 0.13 * way, low, side * 0.13), Vector3(mast + 0.13 * way, high, side * 0.13), 0.013, -1.0, 6)
			f.rod(Vector3(mast + side * 0.13, low, 0.13 * way), Vector3(mast + side * 0.13, high, -0.13 * way), 0.013, -1.0, 6)
	# The arm out over the pit, stayed by a rod from the mast's peak.
	f.paint(&"yellow")
	for z: float in [-1.0, 1.0]:
		f.box(Vector3(1.95, 0.1, 0.035), Vector3(-0.75, top + 0.1, z * 0.08), 0.008)
	f.paint(&"iron").rod(Vector3(mast, top + 0.05, 0.0), Vector3(mast, top + 0.62, 0.0), 0.035).ball(Vector3.ONE * 0.1, Vector3(mast, top + 0.62, 0.0), 10)
	f.paint(&"steel").rod(Vector3(mast, top + 0.6, 0.0), Vector3(0.1, top + 0.16, 0.0), 0.014).rod(Vector3(mast, top + 0.6, 0.0), Vector3(mast - 0.28, top + 0.12, 0.0), 0.014)
	f.paint(&"yellow").rod(Vector3(mast + 0.13, top - 0.7, 0.0), Vector3(-0.7, top + 0.06, 0.0), 0.03)
	f.paint(&"iron").box(Vector3(0.32, 0.26, 0.3), Vector3(mast - 0.32, top + 0.16, 0.0), 0.03)  # counterweight
	# Pulley: the rope runs down through the origin.
	f.paint(&"steel").lathe(PackedVector2Array([Vector2(0.13, -0.035), Vector2(0.13, -0.022), Vector2(0.095, 0.0), Vector2(0.13, 0.022), Vector2(0.13, 0.035)]),
			Vector3(-0.1, top + 0.1, 0.0), Vector3(90.0, 0.0, 0.0), 24)
	f.paint(&"iron").drum(0.03, 0.03, 0.24, Vector3(-0.1, top + 0.1, -0.12), Vector3(90.0, 0.0, 0.0), 6)
	f.paint(&"steel").rod(Vector3(-0.1, top + 0.21, 0.0), Vector3(mast + 0.12, top + 0.21, 0.0), 0.015).rod(Vector3(mast + 0.12, top + 0.21, 0.0), Vector3(mast + 0.2, 1.05, 0.0), 0.015)
	# Winch and motor on the mast.
	f.paint(&"red").box(Vector3(0.2, 0.34, 0.42), Vector3(mast + 0.2, 0.86, -0.02), 0.03)
	f.paint(&"steel").drum(0.12, 0.12, 0.34, Vector3(mast + 0.3, 0.95, -0.17), Vector3(90.0, 0.0, 0.0), 20)
	f.paint(&"iron")
	for z: float in [-0.19, 0.16]:
		f.drum(0.17, 0.17, 0.03, Vector3(mast + 0.3, 0.95, z), Vector3(90.0, 0.0, 0.0), 20)


# A riveted tub with iron hoops, a rolled rim and a bail to hang it by.
static func _bucket(f: MeshForge) -> void:
	var size: Vector3 = MachineView.BUCKET_SIZE
	var half: float = size.y * 0.5
	f.paint(&"wood")
	for i: int in 16:  # staves
		var a: float = TAU * i / 16.0
		f.box(Vector3(0.152, size.y - 0.04, 0.035), Vector3(sin(a) * 0.365, 0.0, cos(a) * 0.365), 0.008, Vector3(0.0, rad_to_deg(a), 0.0))
	f.drum(0.36, 0.36, 0.05, Vector3(0.0, -half + 0.04, 0.0), Vector3.ZERO, 16)
	f.paint(&"iron")
	for y: float in [-0.2, 0.17]:
		f.lathe(PackedVector2Array([Vector2(0.392, y - 0.03), Vector2(0.398, y - 0.025), Vector2(0.398, y + 0.025), Vector2(0.392, y + 0.03), Vector2(0.38, y + 0.03),
				Vector2(0.38, y - 0.03), Vector2(0.392, y - 0.03)]), Vector3.ZERO, Vector3.ZERO, 32)
	f.paint(&"steel").ring(0.375, 0.022, Vector3(0.0, half - 0.02, 0.0), Vector3.ZERO, 32)
	f.tube(MeshForge.curve(PackedVector3Array([Vector3(-0.4, 0.17, 0.0), Vector3(-0.38, 0.36, 0.0), Vector3(-0.22, 0.52, 0.0), Vector3(0.0, 0.57, 0.0),
			Vector3(0.22, 0.52, 0.0), Vector3(0.38, 0.36, 0.0), Vector3(0.4, 0.17, 0.0)])), 0.017)
	for x: float in [-1.0, 1.0]:
		f.box(Vector3(0.03, 0.12, 0.1), Vector3(x * 0.4, 0.17, 0.0), 0.008)
