extends RefCounted
## Builds the tools that need no power: toothpick, spoon, chisel, ice pick,
## steel pickaxe and hand saw. See ToolModels for which way they stand.
## Looks only.


## The models this script makes.
static func ids() -> Array[StringName]:
	return [&"toothpick", &"spoon", &"chisel", &"ice_pick", &"steel_pickaxe", &"hand_saw"]


## Builds tool `id` in `f`.
static func make(id: StringName, f: MeshForge) -> void:
	match id:
		&"toothpick":
			_toothpick(f)
		&"spoon":
			_spoon(f)
		&"chisel":
			_chisel(f)
		&"ice_pick":
			_ice_pick(f)
		&"steel_pickaxe":
			_steel_pickaxe(f)
		&"hand_saw":
			_hand_saw(f)


# A turned party toothpick: grooves at one end, a long point at the other.
static func _toothpick(f: MeshForge) -> void:
	f.paint(&"pale_wood").lathe(PackedVector2Array([Vector2(0.0012, -0.015), Vector2(0.0036, -0.012), Vector2(0.0036, -0.008),
			Vector2(0.0022, -0.0065), Vector2(0.004, -0.004), Vector2(0.004, 0.0), Vector2(0.0024, 0.0015), Vector2(0.0041, 0.005),
			Vector2(0.0042, 0.09), Vector2(0.0034, 0.112), Vector2(0.0005, 0.14)]), Vector3.ZERO, Vector3.ZERO, 12)


# A camp spoon: a flat patterned handle and a hollow bowl.
static func _spoon(f: MeshForge) -> void:
	f.paint(&"steel")
	f.plate(PackedVector2Array([Vector2(-0.006, -0.025), Vector2(0.006, -0.025), Vector2(0.0115, -0.016), Vector2(0.0115, 0.0),
			Vector2(0.0075, 0.03), Vector2(0.0045, 0.075), Vector2(0.0045, 0.12), Vector2(0.008, 0.146), Vector2(-0.008, 0.146),
			Vector2(-0.0045, 0.12), Vector2(-0.0045, 0.075), Vector2(-0.0075, 0.03), Vector2(-0.0115, 0.0), Vector2(-0.0115, -0.016)]),
			0.004, Vector3.ZERO, 0.0014)
	f.paint(&"dark_steel").plate(PackedVector2Array([Vector2(-0.006, -0.012), Vector2(0.006, -0.012), Vector2(0.0035, 0.025),
			Vector2(-0.0035, 0.025)]), 0.0046, Vector3.ZERO, 0.0004)
	# The bowl: the outside from its deepest point to the rim, then back in.
	f.paint(&"steel").at(Vector3(0.0, 0.172, 0.002), Vector3(90.0, 0.0, 0.0), Vector3(0.024, 0.016, 0.034))
	f.lathe(PackedVector2Array([Vector2(0.0, -1.0), Vector2(0.42, -0.9), Vector2(0.74, -0.62), Vector2(0.93, -0.28), Vector2(1.0, 0.0),
			Vector2(0.93, 0.02), Vector2(0.84, -0.25), Vector2(0.66, -0.55), Vector2(0.36, -0.78), Vector2(0.0, -0.86)]),
			Vector3.ZERO, Vector3.ZERO, 22)
	f.at()


# A bench chisel: turned handle, brass ring, steel cap to hit, wide blade.
static func _chisel(f: MeshForge) -> void:
	f.paint(&"wood").lathe(PackedVector2Array([Vector2(0.014, -0.055), Vector2(0.018, -0.05), Vector2(0.0195, -0.03), Vector2(0.018, -0.005),
			Vector2(0.0155, 0.02), Vector2(0.017, 0.04), Vector2(0.0145, 0.052)]))
	f.paint(&"dark_steel").drum(0.0165, 0.0155, 0.011, Vector3(0.0, -0.0645, 0.0))
	f.paint(&"brass").drum(0.0155, 0.0135, 0.016, Vector3(0.0, 0.05, 0.0))
	f.paint(&"steel").lathe(PackedVector2Array([Vector2(0.011, 0.066), Vector2(0.0075, 0.074), Vector2(0.0065, 0.12)]), Vector3.ZERO, Vector3.ZERO, 12)
	f.plate(PackedVector2Array([Vector2(-0.007, 0.112), Vector2(0.007, 0.112), Vector2(0.0145, 0.132), Vector2(0.0165, 0.205),
			Vector2(-0.0165, 0.205), Vector2(-0.0145, 0.132)]), 0.007, Vector3.ZERO, 0.0025)


# A mountaineer's ice axe: a toothed, drooping pick and a flat adze.
static func _ice_pick(f: MeshForge) -> void:
	f.paint(&"wood").at(Vector3.ZERO, Vector3.ZERO, Vector3(1.25, 1.0, 0.85))
	f.drum(0.0135, 0.0125, 0.32, Vector3(0.0, -0.05, 0.0))
	f.at()
	f.paint(&"rubber").drum(0.0195, 0.018, 0.11, Vector3(0.0, -0.062, 0.0))
	for y: float in [-0.045, -0.02, 0.005, 0.03]:
		f.ring(0.019, 0.0022, Vector3(0.0, y, 0.0), Vector3.ZERO, 14)
	f.paint(&"steel").rod(Vector3(0.0, -0.062, 0.0), Vector3(0.0, -0.09, 0.0), 0.007, 0.001)
	f.paint(&"red").drum(0.0185, 0.0185, 0.012, Vector3(0.0, 0.054, 0.0))
	f.paint(&"steel").plate(PackedVector2Array([Vector2(0.03, 0.262), Vector2(0.032, 0.29), Vector2(-0.03, 0.296), Vector2(-0.08, 0.288),
			Vector2(-0.125, 0.268), Vector2(-0.165, 0.236), Vector2(-0.146, 0.24), Vector2(-0.142, 0.232), Vector2(-0.126, 0.244),
			Vector2(-0.12, 0.236), Vector2(-0.104, 0.253), Vector2(-0.098, 0.246), Vector2(-0.082, 0.262), Vector2(-0.03, 0.264)]),
			0.013, Vector3.ZERO, 0.004)
	f.plate(PackedVector2Array([Vector2(-0.012, 0.0), Vector2(0.012, 0.0), Vector2(0.03, 0.075), Vector2(-0.03, 0.075)]), 0.007,
			Vector3(0.028, 0.279, 0.0), 0.0025, Vector3(0.0, 90.0, -98.0))
	f.paint(&"dark_steel").box(Vector3(0.042, 0.056, 0.03), Vector3(0.0, 0.272, 0.0), 0.005)
	_rivets(f, 0.272, 0.016, 0.0045)


# A big two-handed pickaxe: hickory handle, forged head, sharpened tips.
static func _steel_pickaxe(f: MeshForge) -> void:
	f.paint(&"wood").at(Vector3.ZERO, Vector3.ZERO, Vector3(1.3, 1.0, 0.9))
	f.lathe(PackedVector2Array([Vector2(0.015, -0.08), Vector2(0.0185, -0.074), Vector2(0.018, -0.05), Vector2(0.0145, -0.02), Vector2(0.0145, 0.2),
			Vector2(0.0165, 0.32), Vector2(0.0185, 0.43)]))
	f.at()
	f.paint(&"red").drum(0.0205, 0.0205, 0.02, Vector3(0.0, 0.27, 0.0))
	f.paint(&"rubber")
	for i: int in 7:
		f.ring(0.0185, 0.0042, Vector3(0.0, -0.035 + i * 0.0085, 0.0), Vector3(3.0, 0.0, 6.0), 14)
	f.paint(&"dark_steel").plate(PackedVector2Array([Vector2(0.032, 0.364), Vector2(0.032, 0.412), Vector2(-0.032, 0.412), Vector2(-0.1, 0.404),
			Vector2(-0.17, 0.378), Vector2(-0.215, 0.345), Vector2(-0.165, 0.352), Vector2(-0.1, 0.37), Vector2(-0.032, 0.364)]), 0.026, Vector3.ZERO, 0.008)
	f.plate(PackedVector2Array([Vector2(0.03, 0.368), Vector2(0.1, 0.374), Vector2(0.185, 0.348), Vector2(0.19, 0.358), Vector2(0.1, 0.4),
			Vector2(0.03, 0.408)]), 0.05, Vector3.ZERO, 0.006)
	f.paint(&"steel").plate(PackedVector2Array([Vector2(-0.17, 0.3795), Vector2(-0.225, 0.337), Vector2(-0.162, 0.351)]), 0.022, Vector3.ZERO, 0.0065)
	f.plate(PackedVector2Array([Vector2(0.16, 0.3545), Vector2(0.2, 0.34), Vector2(0.203, 0.345), Vector2(0.163, 0.3725)]), 0.054, Vector3.ZERO, 0.003)
	f.paint(&"iron").box(Vector3(0.062, 0.066, 0.056), Vector3(0.0, 0.388, 0.0), 0.009)
	f.paint(&"steel").box(Vector3(0.034, 0.012, 0.008), Vector3(0.0, 0.43, 0.0), 0.002)
	_rivets(f, 0.388, 0.029, 0.0075)


# A carpenter's saw: a shaped wooden grip with brass screws, a toothed blade.
static func _hand_saw(f: MeshForge) -> void:
	var blade: PackedVector2Array = PackedVector2Array([Vector2(0.055, 0.05), Vector2(0.03, 0.335), Vector2(-0.008, 0.34)])
	var teeth: int = 26
	for i: int in teeth:  # cut toward the tip, down the front
		var y: float = 0.335 - i * 0.285 / teeth
		var x: float = lerpf(-0.012, -0.03, float(i) / teeth)
		blade.append(Vector2(x - 0.006, y))
		blade.append(Vector2(x, y - 0.0075))
	blade.append(Vector2(-0.03, 0.042))
	f.paint(&"steel").plate(blade, 0.0028, Vector3.ZERO, 0.0006)
	f.paint(&"wood")
	f.plate(PackedVector2Array([Vector2(-0.034, 0.03), Vector2(-0.03, 0.066), Vector2(0.0, 0.082), Vector2(0.04, 0.088), Vector2(0.06, 0.07),
			Vector2(0.058, 0.032), Vector2(0.03, 0.022), Vector2(-0.012, 0.02)]), 0.022, Vector3.ZERO, 0.005)
	f.tube(MeshForge.curve(PackedVector3Array([Vector3(0.046, 0.05, 0.0), Vector3(0.056, 0.01, 0.0), Vector3(0.05, -0.03, 0.0),
			Vector3(0.03, -0.06, 0.0), Vector3(0.002, -0.07, 0.0), Vector3(-0.014, -0.056, 0.0), Vector3(-0.012, -0.02, 0.0),
			Vector3(-0.02, 0.035, 0.0)])), 0.0125, 12)
	f.paint(&"brass")
	for at: Vector2 in [Vector2(-0.012, 0.05), Vector2(0.018, 0.062), Vector2(0.044, 0.056)]:
		for side: float in [-1.0, 1.0]:
			f.drum(0.0055, 0.0045, 0.002, Vector3(at.x, at.y, side * 0.011), Vector3(90.0 * side, 0.0, 0.0), 12)


# A rivet through the head, showing on both faces.
static func _rivets(f: MeshForge, y: float, half: float, r: float) -> void:
	f.paint(&"steel")
	for side: float in [-1.0, 1.0]:
		f.ball(Vector3(r, r, r * 0.8) * 2.0, Vector3(0.0, y, half * side), 10)
