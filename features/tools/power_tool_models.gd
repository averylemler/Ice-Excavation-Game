extends RefCounted
## Builds the tools with a motor or a beam: power chisel, jackhammer, chainsaw,
## ice auger, thermal drill, plasma cutter, mining laser and nano scalpel.
## See ToolModels for which way they stand. Looks only.


## The models this script makes.
static func ids() -> Array[StringName]:
	return [&"power_chisel", &"jackhammer", &"chainsaw", &"ice_auger", &"thermal_drill", &"plasma_cutter", &"mining_laser", &"nano_scalpel"]


## Builds tool `id` in `f`.
static func make(id: StringName, f: MeshForge) -> void:
	match id:
		&"power_chisel":
			_power_chisel(f)
		&"jackhammer":
			_jackhammer(f)
		&"chainsaw":
			_chainsaw(f)
		&"ice_auger":
			_ice_auger(f)
		&"thermal_drill":
			_thermal_drill(f)
		&"plasma_cutter":
			_plasma_cutter(f)
		&"mining_laser":
			_mining_laser(f)
		&"nano_scalpel":
			_nano_scalpel(f)


## A pistol grip off the front of a tool at height `y`: rubber, with a trigger
## (`button`) and a foot (`foot`: a battery, or just the end of the grip).
static func grip(f: MeshForge, y: float, start: float, button: StringName, foot: StringName, foot_size: Vector3) -> void:
	var a: Vector3 = Vector3(-start, y, 0.0)
	var b: Vector3 = a + Vector3(-0.095, -0.022, 0.0)
	f.paint(&"rubber").at(Vector3.ZERO, Vector3.ZERO, Vector3(1.0, 1.25, 0.95))
	f.rod(Vector3(a.x + 0.012, a.y / 1.25, 0.0), Vector3(b.x, b.y / 1.25, 0.0), 0.0165, 0.015, 12)
	f.at()
	for i: int in 4:
		f.ring(0.0165, 0.0026, a.lerp(b, 0.35 + i * 0.16), Vector3(0.0, 0.0, 77.0), 12)
	f.paint(button).box(Vector3(0.026, 0.01, 0.012), a + Vector3(-0.024, 0.02, 0.0), 0.003, Vector3(0.0, 0.0, 12.0))
	f.paint(foot).box(foot_size, b + Vector3(-foot_size.x * 0.4, -0.004, 0.0), 0.006, Vector3(0.0, 0.0, 13.0))


## Dark cooling slots in rows up both sides of a body `half` thick.
static func vents(f: MeshForge, y: float, half: float, count: int, width: float) -> void:
	f.paint(&"plastic")
	for side: float in [-1.0, 1.0]:
		for i: int in count:
			f.box(Vector3(width, 0.004, 0.005), Vector3(0.0, y + i * 0.009, side * half), 0.001)


static func _power_chisel(f: MeshForge) -> void:
	f.paint(&"yellow").lathe(PackedVector2Array([Vector2(0.024, -0.02), Vector2(0.032, -0.012), Vector2(0.034, 0.02), Vector2(0.036, 0.09),
			Vector2(0.033, 0.13), Vector2(0.024, 0.155)]), Vector3.ZERO, Vector3.ZERO, 20)
	f.box(Vector3(0.05, 0.075, 0.056), Vector3(-0.012, 0.045, 0.0), 0.01)
	f.paint(&"plastic").drum(0.0365, 0.0365, 0.012, Vector3(0.0, 0.096, 0.0), Vector3.ZERO, 20)
	f.drum(0.03, 0.025, 0.012, Vector3(0.0, -0.03, 0.0), Vector3.ZERO, 20)
	vents(f, 0.045, 0.029, 5, 0.03)
	grip(f, 0.03, 0.025, &"red", &"plastic", Vector3(0.036, 0.066, 0.046))
	f.paint(&"iron").lathe(PackedVector2Array([Vector2(0.021, 0.152), Vector2(0.021, 0.178), Vector2(0.018, 0.182), Vector2(0.018, 0.196),
			Vector2(0.012, 0.206)]), Vector3.ZERO, Vector3.ZERO, 16)
	f.paint(&"steel").drum(0.0075, 0.0075, 0.07, Vector3(0.0, 0.2, 0.0), Vector3.ZERO, 6)
	f.plate(PackedVector2Array([Vector2(-0.007, 0.262), Vector2(0.007, 0.262), Vector2(0.018, 0.29), Vector2(0.018, 0.33), Vector2(-0.018, 0.33),
			Vector2(-0.018, 0.29)]), 0.009, Vector3.ZERO, 0.0035)


static func _jackhammer(f: MeshForge) -> void:
	f.paint(&"red").lathe(PackedVector2Array([Vector2(0.03, -0.012), Vector2(0.046, 0.0), Vector2(0.05, 0.012), Vector2(0.05, 0.075), Vector2(0.044, 0.085)]),
			Vector3.ZERO, Vector3.ZERO, 20)
	f.paint(&"dark_steel").drum(0.037, 0.037, 0.13, Vector3(0.0, 0.08, 0.0))
	for i: int in 7:  # cooling fins
		f.drum(0.048, 0.048, 0.006, Vector3(0.0, 0.092 + i * 0.015, 0.0), Vector3.ZERO, 18, 0.0015)
	f.paint(&"red").lathe(PackedVector2Array([Vector2(0.044, 0.2), Vector2(0.05, 0.208), Vector2(0.05, 0.236), Vector2(0.034, 0.27)]), Vector3.ZERO, Vector3.ZERO, 20)
	f.paint(&"steel")
	for i: int in 4:  # the long bolts that hold it together
		var a: float = TAU * (i + 0.5) / 4.0
		f.rod(Vector3(cos(a) * 0.05, 0.05, sin(a) * 0.05), Vector3(cos(a) * 0.05, 0.225, sin(a) * 0.05), 0.0045, -1.0, 6)
	f.paint(&"iron").box(Vector3(0.15, 0.03, 0.034), Vector3(0.0, 0.015, 0.0), 0.007)
	for side: float in [-1.0, 1.0]:
		f.paint(&"iron").rod(Vector3(side * 0.07, 0.015, 0.0), Vector3(side * 0.17, 0.0, 0.0), 0.0095)
		f.paint(&"rubber").rod(Vector3(side * 0.085, 0.013, 0.0), Vector3(side * 0.168, 0.0005, 0.0), 0.0155, 0.0145, 12)
		for i: int in 4:
			f.ring(0.0152, 0.0025, Vector3(side * (0.095 + i * 0.019), 0.0115 - i * 0.0029, 0.0), Vector3(0.0, 0.0, 90.0), 12)
	f.paint(&"yellow").rod(Vector3(0.075, 0.034, 0.0), Vector3(0.135, 0.021, 0.0), 0.0045)
	f.paint(&"rubber").tube(MeshForge.curve(PackedVector3Array([Vector3(0.0, -0.01, 0.0), Vector3(0.0, -0.05, 0.005), Vector3(0.025, -0.08, 0.02),
			Vector3(0.07, -0.088, 0.03)])), 0.0095, 10)
	f.paint(&"brass").drum(0.0135, 0.0125, 0.018, Vector3(0.0, -0.028, 0.0), Vector3.ZERO, 6)
	f.paint(&"iron").drum(0.026, 0.024, 0.045, Vector3(0.0, 0.262, 0.0), Vector3.ZERO, 6)
	f.paint(&"steel").drum(0.0135, 0.0135, 0.1, Vector3(0.0, 0.3, 0.0))
	f.drum(0.02, 0.02, 0.012, Vector3(0.0, 0.315, 0.0))
	f.lathe(PackedVector2Array([Vector2(0.0135, 0.395), Vector2(0.013, 0.42), Vector2(0.002, 0.468)]), Vector3.ZERO, Vector3.ZERO, 4)


static func _chainsaw(f: MeshForge) -> void:
	# Engine housing, seen from the side, with the starter on its cover.
	f.paint(&"orange").plate(PackedVector2Array([Vector2(-0.046, -0.03), Vector2(0.05, -0.035), Vector2(0.056, 0.02), Vector2(0.05, 0.085),
			Vector2(0.02, 0.105), Vector2(-0.046, 0.098)]), 0.078, Vector3.ZERO, 0.01)
	f.paint(&"plastic").plate(PackedVector2Array([Vector2(-0.04, -0.02), Vector2(0.04, -0.024), Vector2(0.044, 0.07), Vector2(-0.04, 0.082)]), 0.092, Vector3.ZERO, 0.005)
	f.paint(&"orange").drum(0.03, 0.026, 0.007, Vector3(0.002, 0.026, 0.044), Vector3(90.0, 0.0, 0.0), 20)
	f.paint(&"iron")
	for i: int in 6:
		f.box(Vector3(0.004, 0.034, 0.003), Vector3(0.002, 0.026, 0.0515), 0.0008, Vector3(0.0, 0.0, i * 30.0))
	f.paint(&"white").box(Vector3(0.004, 0.05, 0.026), Vector3(0.057, 0.032, 0.0), 0.001)
	# Front handle over the top, rear handle with its trigger.
	f.paint(&"rubber").tube(MeshForge.curve(PackedVector3Array([Vector3(-0.03, 0.06, 0.044), Vector3(0.03, 0.066, 0.058), Vector3(0.085, 0.07, 0.03),
			Vector3(0.09, 0.07, -0.02), Vector3(0.05, 0.066, -0.055), Vector3(-0.02, 0.05, -0.046)])), 0.0085, 10)
	f.tube(MeshForge.curve(PackedVector3Array([Vector3(0.036, -0.02, 0.0), Vector3(0.05, -0.07, 0.0), Vector3(0.036, -0.105, 0.0), Vector3(-0.005, -0.108, 0.0),
			Vector3(-0.03, -0.075, 0.0), Vector3(-0.032, -0.02, 0.0)])), 0.0115, 10)
	f.paint(&"red").box(Vector3(0.01, 0.026, 0.01), Vector3(0.03, -0.058, 0.0), 0.002, Vector3(0.0, 0.0, 14.0))
	f.paint(&"plastic").plate(PackedVector2Array([Vector2(0.045, 0.1), Vector2(0.092, 0.115), Vector2(0.088, 0.125), Vector2(0.03, 0.112)]), 0.075, Vector3.ZERO, 0.003)
	# The bar, and the chain running round it.
	var rim: PackedVector2Array = PackedVector2Array([Vector2(0.027, 0.09)])
	for i: int in 9:
		var a: float = PI * i / 8.0
		rim.append(Vector2(cos(a) * 0.027, 0.375 + sin(a) * 0.027))
	rim.append(Vector2(-0.027, 0.09))
	f.paint(&"steel").plate(rim, 0.007, Vector3.ZERO, 0.0015)
	f.paint(&"iron").plate(PackedVector2Array([Vector2(-0.003, 0.15), Vector2(0.003, 0.15), Vector2(0.003, 0.32), Vector2(-0.003, 0.32)]), 0.0076)
	f.drum(0.012, 0.012, 0.009, Vector3(0.0, 0.375, -0.0045), Vector3(90.0, 0.0, 0.0), 12)
	var walked: float = 0.0
	for i: int in rim.size() - 1:
		var a: Vector2 = rim[i]
		var b: Vector2 = rim[i + 1]
		var way: Vector2 = (b - a).normalized()
		var out: Vector2 = Vector2(way.y, -way.x)
		var turn: Vector3 = Vector3(0.0, 0.0, rad_to_deg(way.angle()))
		var mid: Vector2 = (a + b) * 0.5 + out * 0.002
		f.paint(&"iron").box(Vector3(a.distance_to(b) + 0.002, 0.007, 0.0095), Vector3(mid.x, mid.y, 0.0), 0.001, turn)
		f.paint(&"steel")
		while walked < a.distance_to(b):  # cutters
			var p: Vector2 = a + way * walked + out * 0.0075
			f.box(Vector3(0.009, 0.0065, 0.0085), Vector3(p.x, p.y, 0.0), 0.0015, turn + Vector3(0.0, 0.0, 12.0))
			walked += 0.021
		walked -= a.distance_to(b)


static func _ice_auger(f: MeshForge) -> void:
	f.paint(&"green").lathe(PackedVector2Array([Vector2(0.026, -0.03), Vector2(0.04, -0.02), Vector2(0.043, 0.0), Vector2(0.043, 0.075), Vector2(0.036, 0.1),
			Vector2(0.024, 0.112)]), Vector3.ZERO, Vector3.ZERO, 20)
	f.paint(&"plastic").drum(0.0445, 0.0445, 0.014, Vector3(0.0, 0.06, 0.0), Vector3.ZERO, 20)
	f.drum(0.03, 0.03, 0.012, Vector3(0.0, -0.038, 0.0), Vector3.ZERO, 20)
	vents(f, 0.0, 0.041, 5, 0.026)
	f.paint(&"iron").box(Vector3(0.09, 0.024, 0.03), Vector3(0.0, 0.022, 0.0), 0.005)
	for side: float in [-1.0, 1.0]:  # bent bars with grips
		f.paint(&"iron").tube(MeshForge.curve(PackedVector3Array([Vector3(side * 0.04, 0.022, 0.0), Vector3(side * 0.085, 0.022, 0.0),
				Vector3(side * 0.11, 0.0, 0.0), Vector3(side * 0.118, -0.05, 0.0)])), 0.0075, 10)
		f.paint(&"rubber").rod(Vector3(side * 0.112, -0.004, 0.0), Vector3(side * 0.12, -0.066, 0.0), 0.0135, -1.0, 12)
	f.paint(&"red").box(Vector3(0.008, 0.024, 0.01), Vector3(-0.098, -0.018, 0.0), 0.002, Vector3(0.0, 0.0, -8.0))
	f.paint(&"iron").drum(0.021, 0.018, 0.026, Vector3(0.0, 0.108, 0.0), Vector3.ZERO, 6)
	f.paint(&"steel").drum(0.0095, 0.0085, 0.325, Vector3(0.0, 0.125, 0.0))
	f.thread(0.007, 0.034, 0.03, 0.27, 5.0, 0.003, Vector3(0.0, 0.165, 0.0))
	f.lathe(PackedVector2Array([Vector2(0.0085, 0.44), Vector2(0.011, 0.448), Vector2(0.001, 0.485)]), Vector3.ZERO, Vector3.ZERO, 6)
	for side: float in [-1.0, 1.0]:
		f.plate(PackedVector2Array([Vector2(side * 0.006, 0.432), Vector2(side * 0.034, 0.432), Vector2(side * 0.036, 0.452), Vector2(side * 0.006, 0.445)]), 0.004, Vector3.ZERO, 0.0012)


static func _thermal_drill(f: MeshForge) -> void:
	f.paint(&"orange").lathe(PackedVector2Array([Vector2(0.03, -0.025), Vector2(0.042, -0.014), Vector2(0.045, 0.01), Vector2(0.045, 0.1), Vector2(0.034, 0.125)]),
			Vector3.ZERO, Vector3.ZERO, 20)
	f.box(Vector3(0.05, 0.08, 0.075), Vector3(-0.022, 0.05, 0.0), 0.012)
	f.paint(&"plastic").drum(0.0465, 0.0465, 0.01, Vector3(0.0, 0.088, 0.0), Vector3.ZERO, 20)
	vents(f, 0.03, 0.038, 5, 0.03)
	grip(f, 0.022, 0.04, &"yellow", &"plastic", Vector3(0.034, 0.05, 0.036))
	f.paint(&"rubber").tube(MeshForge.curve(PackedVector3Array([Vector3(0.04, 0.0, 0.0), Vector3(0.075, 0.03, 0.0), Vector3(0.07, 0.1, 0.0), Vector3(0.028, 0.145, 0.0)])), 0.006)
	f.paint(&"white").drum(0.026, 0.023, 0.075, Vector3(0.0, 0.122, 0.0))
	f.paint(&"copper")
	for i: int in 6:  # heating coil
		f.ring(0.0275 - i * 0.0004, 0.0035, Vector3(0.0, 0.134 + i * 0.0105, 0.0), Vector3(4.0, 0.0, 0.0), 16)
	f.paint(&"dark_steel").lathe(PackedVector2Array([Vector2(0.02, 0.197), Vector2(0.02, 0.21), Vector2(0.013, 0.222)]))
	f.lathe(PackedVector2Array([Vector2(0.0125, 0.215), Vector2(0.012, 0.29), Vector2(0.009, 0.315)]), Vector3.ZERO, Vector3.ZERO, 12)
	f.paint(&"hot_glow").thread(0.01, 0.0195, 0.013, 0.095, 3.0, 0.004, Vector3(0.0, 0.222, 0.0))
	f.lathe(PackedVector2Array([Vector2(0.0115, 0.312), Vector2(0.011, 0.322), Vector2(0.001, 0.352)]), Vector3.ZERO, Vector3.ZERO, 12)


static func _plasma_cutter(f: MeshForge) -> void:
	f.paint(&"plastic").plate(PackedVector2Array([Vector2(-0.034, -0.03), Vector2(0.03, -0.038), Vector2(0.042, -0.01), Vector2(0.042, 0.12), Vector2(0.026, 0.19),
			Vector2(-0.022, 0.19), Vector2(-0.036, 0.13)]), 0.058, Vector3.ZERO, 0.012)
	f.paint(&"white").plate(PackedVector2Array([Vector2(-0.004, -0.02), Vector2(0.034, -0.024), Vector2(0.036, 0.1), Vector2(0.018, 0.15), Vector2(-0.004, 0.14)]), 0.067, Vector3.ZERO, 0.006)
	f.paint(&"cyan_glow")
	for side: float in [-1.0, 1.0]:
		f.box(Vector3(0.006, 0.1, 0.004), Vector3(-0.015, 0.075, side * 0.029), 0.001)
		for i: int in 3:
			f.box(Vector3(0.016, 0.005, 0.003), Vector3(0.016, 0.02 + i * 0.012, side * 0.0335), 0.001)
	grip(f, 0.012, 0.03, &"cyan_glow", &"plastic", Vector3(0.024, 0.034, 0.034))
	f.paint(&"glass").drum(0.0155, 0.0155, 0.085, Vector3(0.054, 0.02, 0.0))  # energy cell
	f.paint(&"cyan_glow").drum(0.0162, 0.0162, 0.045, Vector3(0.054, 0.04, 0.0))
	f.paint(&"dark_steel").drum(0.018, 0.018, 0.01, Vector3(0.054, 0.014, 0.0)).drum(0.018, 0.018, 0.01, Vector3(0.054, 0.1, 0.0))
	f.lathe(PackedVector2Array([Vector2(0.024, 0.185), Vector2(0.026, 0.2), Vector2(0.018, 0.215)]))
	for i: int in 3:  # prongs that hold the arc
		f.paint(&"steel").at(Vector3.ZERO, Vector3(0.0, 120.0 * i + 90.0, 0.0))
		f.plate(PackedVector2Array([Vector2(0.012, 0.208), Vector2(0.024, 0.208), Vector2(0.03, 0.255), Vector2(0.008, 0.325), Vector2(0.018, 0.255)]), 0.008, Vector3.ZERO, 0.002)
	f.at()
	f.paint(&"copper").drum(0.007, 0.004, 0.05, Vector3(0.0, 0.212, 0.0))
	f.paint(&"cyan_glow").ball(Vector3(0.015, 0.062, 0.015), Vector3(0.0, 0.29, 0.0))


static func _mining_laser(f: MeshForge) -> void:
	f.paint(&"white").plate(PackedVector2Array([Vector2(-0.036, -0.04), Vector2(0.04, -0.05), Vector2(0.05, -0.02), Vector2(0.05, 0.13), Vector2(0.03, 0.17),
			Vector2(-0.03, 0.17), Vector2(-0.042, 0.13)]), 0.074, Vector3.ZERO, 0.014)
	f.paint(&"plastic").plate(PackedVector2Array([Vector2(-0.034, 0.0), Vector2(0.01, 0.0), Vector2(0.02, 0.03), Vector2(0.02, 0.14), Vector2(-0.034, 0.14)]), 0.082, Vector3.ZERO, 0.004)
	f.paint(&"red_glow")
	for side: float in [-1.0, 1.0]:  # the beam charging, seen through slots
		for i: int in 4:
			f.box(Vector3(0.03, 0.009, 0.003), Vector3(-0.008, 0.045 + i * 0.024, side * 0.0415), 0.001)
	f.paint(&"red").box(Vector3(0.006, 0.12, 0.05), Vector3(0.051, 0.055, 0.0), 0.002)
	grip(f, 0.012, 0.036, &"red", &"white", Vector3(0.024, 0.036, 0.036))
	f.paint(&"rubber").tube(MeshForge.curve(PackedVector3Array([Vector3(0.045, 0.0, 0.02), Vector3(0.08, 0.03, 0.02), Vector3(0.075, 0.13, 0.015), Vector3(0.03, 0.18, 0.01)])), 0.006)
	f.paint(&"dark_steel").lathe(PackedVector2Array([Vector2(0.034, 0.165), Vector2(0.036, 0.172), Vector2(0.036, 0.182), Vector2(0.024, 0.19), Vector2(0.022, 0.26)]),
			Vector3.ZERO, Vector3.ZERO, 20)
	for i: int in 4:  # cooling rings round the barrel
		f.drum(0.033 - i * 0.0015, 0.033 - i * 0.0015, 0.006, Vector3(0.0, 0.197 + i * 0.015, 0.0), Vector3.ZERO, 20, 0.0015)
	f.paint(&"white").lathe(PackedVector2Array([Vector2(0.024, 0.255), Vector2(0.034, 0.268), Vector2(0.036, 0.315), Vector2(0.028, 0.32), Vector2(0.024, 0.3), Vector2(0.0, 0.298)]),
			Vector3.ZERO, Vector3.ZERO, 20)
	f.paint(&"red_glow").ball(Vector3(0.046, 0.02, 0.046), Vector3(0.0, 0.302, 0.0))


static func _nano_scalpel(f: MeshForge) -> void:
	f.paint(&"white").lathe(PackedVector2Array([Vector2(0.006, -0.07), Vector2(0.0115, -0.062), Vector2(0.0125, 0.0), Vector2(0.0105, 0.07), Vector2(0.007, 0.1)]))
	f.paint(&"plastic").drum(0.0135, 0.013, 0.04, Vector3(0.0, 0.02, 0.0))
	f.paint(&"cyan_glow").ring(0.0125, 0.0018, Vector3(0.0, 0.012, 0.0)).ring(0.0115, 0.0018, Vector3(0.0, 0.066, 0.0))
	f.paint(&"steel").drum(0.0065, 0.005, 0.02, Vector3(0.0, 0.098, 0.0))
	f.paint(&"cyan_glow").plate(PackedVector2Array([Vector2(-0.003, 0.115), Vector2(0.004, 0.115), Vector2(0.004, 0.15), Vector2(-0.006, 0.178)]), 0.003, Vector3.ZERO, 0.001)
