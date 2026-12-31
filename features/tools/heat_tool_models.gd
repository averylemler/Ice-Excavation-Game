extends RefCounted
## Builds the tools that melt: hair dryer, heat gun, blowtorch, steam lance
## and thermal lance. See ToolModels for which way they stand. Looks only.

const Power: GDScript = preload("res://features/tools/power_tool_models.gd")


## The models this script makes.
static func ids() -> Array[StringName]:
	return [&"hair_dryer", &"heat_gun", &"blowtorch", &"steam_lance", &"thermal_lance"]


## Builds tool `id` in `f`.
static func make(id: StringName, f: MeshForge) -> void:
	match id:
		&"hair_dryer":
			_hair_dryer(f)
		&"heat_gun":
			_heat_gun(f)
		&"blowtorch":
			_blowtorch(f)
		&"steam_lance":
			_steam_lance(f)
		&"thermal_lance":
			_thermal_lance(f)


# A mouth at height `y`: a dark open end of radius `r` with hot wires inside.
static func _hot_mouth(f: MeshForge, y: float, r: float, glow: StringName) -> void:
	f.paint(glow).drum(r * 0.82, r * 0.82, 0.002, Vector3(0.0, y - 0.012, 0.0))
	f.paint(&"iron")
	for i: int in 3:
		f.box(Vector3(r * 1.8, 0.002, 0.0025), Vector3(0.0, y - 0.005, 0.0), 0.0005, Vector3(0.0, i * 60.0, 0.0))


static func _hair_dryer(f: MeshForge) -> void:
	f.paint(&"pink").lathe(PackedVector2Array([Vector2(0.034, -0.02), Vector2(0.041, -0.01), Vector2(0.044, 0.015), Vector2(0.042, 0.05), Vector2(0.033, 0.1), Vector2(0.03, 0.125)]),
			Vector3.ZERO, Vector3.ZERO, 22)
	f.paint(&"plastic").lathe(PackedVector2Array([Vector2(0.031, 0.12), Vector2(0.032, 0.128), Vector2(0.029, 0.172), Vector2(0.025, 0.172), Vector2(0.025, 0.155), Vector2(0.0, 0.155)]),
			Vector3.ZERO, Vector3.ZERO, 22)
	_hot_mouth(f, 0.171, 0.027, &"hot_glow")
	f.paint(&"white").ring(0.0325, 0.003, Vector3(0.0, 0.122, 0.0))
	f.paint(&"plastic").drum(0.034, 0.03, 0.008, Vector3(0.0, -0.027, 0.0), Vector3.ZERO, 22)
	f.paint(&"dark_steel")
	for r: float in [0.01, 0.018, 0.026]:  # the grille the air goes in
		f.ring(r, 0.0016, Vector3(0.0, -0.0275, 0.0), Vector3.ZERO, 18)
	f.paint(&"pink").at(Vector3.ZERO, Vector3.ZERO, Vector3(1.0, 1.35, 1.0))
	f.rod(Vector3(-0.03, 0.02, 0.0), Vector3(-0.145, -0.008, 0.0), 0.0165, 0.0145, 14)
	f.at()
	f.paint(&"white").box(Vector3(0.02, 0.008, 0.012), Vector3(-0.072, 0.036, 0.0), 0.002, Vector3(0.0, 0.0, 18.0))
	f.paint(&"red").box(Vector3(0.013, 0.008, 0.012), Vector3(-0.094, 0.0295, 0.0), 0.002, Vector3(0.0, 0.0, 18.0))
	f.paint(&"rubber").drum(0.01, 0.006, 0.025, Vector3(-0.142, -0.01, 0.0), Vector3(0.0, 0.0, 100.0), 12)
	f.tube(MeshForge.curve(PackedVector3Array([Vector3(-0.16, -0.012, 0.0), Vector3(-0.185, -0.022, 0.002), Vector3(-0.19, -0.055, 0.008), Vector3(-0.165, -0.08, 0.012)])), 0.0035)


static func _heat_gun(f: MeshForge) -> void:
	f.paint(&"blue").lathe(PackedVector2Array([Vector2(0.03, -0.03), Vector2(0.038, -0.02), Vector2(0.04, 0.02), Vector2(0.038, 0.09), Vector2(0.03, 0.115)]), Vector3.ZERO, Vector3.ZERO, 20)
	f.paint(&"plastic").drum(0.0415, 0.0405, 0.028, Vector3(0.0, -0.012, 0.0), Vector3.ZERO, 20)
	f.drum(0.031, 0.031, 0.008, Vector3(0.0, -0.036, 0.0), Vector3.ZERO, 20)
	Power.call(&"vents", f, 0.04, 0.036, 5, 0.026)
	Power.call(&"grip", f, 0.025, 0.03, &"yellow", &"blue", Vector3(0.026, 0.044, 0.036))
	f.paint(&"yellow").drum(0.032, 0.031, 0.01, Vector3(0.0, 0.111, 0.0), Vector3.ZERO, 20)
	f.paint(&"steel").lathe(PackedVector2Array([Vector2(0.026, 0.118), Vector2(0.026, 0.19), Vector2(0.021, 0.2), Vector2(0.021, 0.235), Vector2(0.018, 0.235), Vector2(0.018, 0.215), Vector2(0.0, 0.215)]),
			Vector3.ZERO, Vector3.ZERO, 20)
	f.paint(&"plastic")
	for i: int in 6:  # slots in the guard round the hot pipe
		var a: float = TAU * i / 6.0
		f.box(Vector3(0.006, 0.045, 0.004), Vector3(sin(a) * 0.0255, 0.152, cos(a) * 0.0255), 0.001, Vector3(0.0, rad_to_deg(a), 0.0))
	_hot_mouth(f, 0.234, 0.0205, &"hot_glow")


static func _blowtorch(f: MeshForge) -> void:
	# Gas bottle in the hand, brass valve, bent pipe and a blue flame.
	f.paint(&"red").lathe(PackedVector2Array([Vector2(0.034, -0.095), Vector2(0.04, -0.09), Vector2(0.04, 0.05), Vector2(0.034, 0.068), Vector2(0.018, 0.08)]), Vector3.ZERO, Vector3.ZERO, 20)
	f.paint(&"white").drum(0.0405, 0.0405, 0.05, Vector3(0.0, -0.04, 0.0), Vector3.ZERO, 20, 0.0)
	f.paint(&"plastic").drum(0.0408, 0.0408, 0.006, Vector3(0.0, -0.046, 0.0), Vector3.ZERO, 20, 0.0).drum(0.0408, 0.0408, 0.006, Vector3(0.0, 0.01, 0.0), Vector3.ZERO, 20, 0.0)
	f.paint(&"yellow").plate(PackedVector2Array([Vector2(-0.013, -0.028), Vector2(0.013, -0.028), Vector2(0.0, -0.002)]), 0.002, Vector3(0.0, 0.0, 0.0405))
	f.paint(&"brass").drum(0.017, 0.015, 0.03, Vector3(0.0, 0.078, 0.0), Vector3.ZERO, 6).drum(0.011, 0.011, 0.03, Vector3(0.0, 0.105, 0.0))
	f.rod(Vector3(0.0, 0.093, 0.0), Vector3(0.036, 0.093, 0.0), 0.006)
	f.paint(&"plastic").drum(0.0155, 0.0155, 0.012, Vector3(0.046, 0.093, 0.0), Vector3(0.0, 0.0, 90.0), 8)
	f.paint(&"plastic").box(Vector3(0.022, 0.034, 0.024), Vector3(-0.018, 0.112, 0.0), 0.005)
	f.paint(&"red").box(Vector3(0.012, 0.018, 0.012), Vector3(-0.03, 0.108, 0.0), 0.003)
	f.paint(&"copper").tube(MeshForge.curve(PackedVector3Array([Vector3(0.0, 0.13, 0.0), Vector3(0.0, 0.16, 0.0), Vector3(-0.008, 0.185, 0.0), Vector3(-0.012, 0.205, 0.0)])), 0.0065, 10)
	f.paint(&"steel").lathe(PackedVector2Array([Vector2(0.009, 0.198), Vector2(0.0165, 0.21), Vector2(0.0175, 0.26), Vector2(0.0145, 0.26), Vector2(0.0135, 0.225), Vector2(0.0, 0.225)]), Vector3(-0.012, 0.0, 0.0))
	f.paint(&"iron")
	for i: int in 6:
		var a: float = TAU * i / 6.0
		f.ball(Vector3.ONE * 0.007, Vector3(-0.012 + sin(a) * 0.0165, 0.222, cos(a) * 0.0165), 8)
	f.paint(&"flame").lathe(PackedVector2Array([Vector2(0.009, 0.24), Vector2(0.0105, 0.265), Vector2(0.007, 0.295), Vector2(0.0005, 0.325)]), Vector3(-0.012, 0.0, 0.0), Vector3.ZERO, 12)


static func _steam_lance(f: MeshForge) -> void:
	# A little boiler with a gauge, and a long wrapped pipe.
	f.paint(&"steel").lathe(PackedVector2Array([Vector2(0.026, -0.06), Vector2(0.036, -0.05), Vector2(0.036, 0.05), Vector2(0.026, 0.064), Vector2(0.012, 0.072)]), Vector3.ZERO, Vector3.ZERO, 20)
	f.paint(&"brass").drum(0.0375, 0.0375, 0.008, Vector3(0.0, -0.045, 0.0), Vector3.ZERO, 20, 0.001).drum(0.0375, 0.0375, 0.008, Vector3(0.0, 0.036, 0.0), Vector3.ZERO, 20, 0.001)
	f.drum(0.021, 0.021, 0.012, Vector3(0.0, 0.0, 0.032), Vector3(90.0, 0.0, 0.0), 18)  # gauge
	f.paint(&"dial").drum(0.0175, 0.0175, 0.002, Vector3(0.0, 0.0, 0.043), Vector3(90.0, 0.0, 0.0), 18, 0.0)
	f.paint(&"red").box(Vector3(0.0025, 0.016, 0.002), Vector3(0.004, 0.005, 0.046), 0.0004, Vector3(0.0, 0.0, -40.0))
	Power.call(&"grip", f, 0.02, 0.028, &"brass", &"iron", Vector3(0.016, 0.03, 0.03))
	f.paint(&"brass").rod(Vector3(0.028, 0.05, 0.0), Vector3(0.054, 0.066, 0.0), 0.005)
	f.paint(&"red").ring(0.013, 0.0035, Vector3(0.056, 0.067, 0.0), Vector3(0.0, 0.0, -58.0), 14)
	f.paint(&"steel").drum(0.0095, 0.0085, 0.34, Vector3(0.0, 0.066, 0.0))
	f.paint(&"felt")
	for i: int in 11:  # cloth wrap, so it can be held
		f.ring(0.0115, 0.0058, Vector3(0.0, 0.125 + i * 0.0095, 0.0), Vector3(8.0, 0.0, 5.0), 12)
	f.paint(&"brass").drum(0.0145, 0.0135, 0.016, Vector3(0.0, 0.084, 0.0), Vector3.ZERO, 6).drum(0.0135, 0.0125, 0.014, Vector3(0.0, 0.3, 0.0), Vector3.ZERO, 6)
	f.lathe(PackedVector2Array([Vector2(0.0095, 0.372), Vector2(0.0155, 0.384), Vector2(0.015, 0.41), Vector2(0.011, 0.42), Vector2(0.009, 0.42), Vector2(0.009, 0.41), Vector2(0.0, 0.41)]))
	f.paint(&"hot_glow").drum(0.0085, 0.0085, 0.002, Vector3(0.0, 0.4115, 0.0), Vector3.ZERO, 12, 0.0)


static func _thermal_lance(f: MeshForge) -> void:
	f.paint(&"iron").drum(0.021, 0.021, 0.3, Vector3(0.0, -0.05, 0.0))
	for side: float in [-1.0, 1.0]:  # fuel and oxygen, one bottle each side
		f.paint(&"red" if side < 0.0 else &"blue").at(Vector3(0.018, 0.0, side * 0.034))
		f.lathe(PackedVector2Array([Vector2(0.014, -0.075), Vector2(0.0195, -0.068), Vector2(0.0195, 0.065), Vector2(0.01, 0.082)]))
		f.paint(&"brass").drum(0.008, 0.007, 0.016, Vector3(0.0, 0.079, 0.0), Vector3.ZERO, 6).at()
		f.paint(&"rubber").tube(MeshForge.curve(PackedVector3Array([Vector3(0.018, 0.092, side * 0.034), Vector3(0.022, 0.12, side * 0.036), Vector3(0.014, 0.15, side * 0.026), Vector3(0.0, 0.165, side * 0.015)])), 0.0045)
	f.paint(&"yellow").drum(0.0225, 0.0225, 0.014, Vector3(0.0, 0.105, 0.0)).drum(0.0225, 0.0225, 0.014, Vector3(0.0, 0.18, 0.0))
	f.paint(&"plastic").box(Vector3(0.075, 0.016, 0.1), Vector3(0.014, 0.03, 0.0), 0.004).box(Vector3(0.075, 0.016, 0.1), Vector3(0.014, -0.04, 0.0), 0.004)
	Power.call(&"grip", f, 0.02, 0.018, &"red", &"iron", Vector3(0.016, 0.03, 0.03))
	# A ribbed heat shield, then the pipe burning at the end.
	f.paint(&"steel").lathe(PackedVector2Array([Vector2(0.022, 0.235), Vector2(0.044, 0.25), Vector2(0.046, 0.256), Vector2(0.022, 0.248)]), Vector3.ZERO, Vector3.ZERO, 20)
	f.paint(&"dark_steel").drum(0.0165, 0.0165, 0.14, Vector3(0.0, 0.245, 0.0))
	for i: int in 5:
		f.ring(0.0165, 0.0032, Vector3(0.0, 0.272 + i * 0.016, 0.0), Vector3.ZERO, 16)
	f.paint(&"copper").drum(0.0185, 0.016, 0.03, Vector3(0.0, 0.358, 0.0))
	f.paint(&"hot_glow").lathe(PackedVector2Array([Vector2(0.0155, 0.386), Vector2(0.015, 0.4), Vector2(0.012, 0.41), Vector2(0.007, 0.412), Vector2(0.006, 0.395), Vector2(0.0, 0.395)]))
