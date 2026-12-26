class_name IceChandelier
## The great chandelier of cut ice that hangs in the middle of the museum's
## main hall, and the small wall lamps that match it. Crystals and lights
## only; the pieces are drawn as two meshes (ice and flames).
## Pure builder: makes nodes under `parent`, holds no game state.


## Hangs a chandelier `wide` metres across whose rod starts at `hook` (in
## `parent` space) and whose lowest crystal ends `drop` metres under it.
## Returns its lamp.
static func hang(parent: Node3D, hook: Vector3, wide: float, drop: float, ice: Material, flame: Material) -> OmniLight3D:
	var root: Node3D = Node3D.new()
	root.name = "Chandelier"
	root.position = hook
	parent.add_child(root)
	var cut: HallMesh = HallMesh.new()
	var fire: HallMesh = HallMesh.new()
	cut.paint(ArchedWall.TRIM)
	var r: float = wide * 0.5
	var foot: float = -drop
	var body: float = r * 1.7  # height of the lit part, from the top crown to the lowest ring
	var low: float = foot + r * 0.65
	cut.lathe(PackedVector2Array([Vector2(0.05, low + body), Vector2(0.05, 0.0)]), Vector3.ZERO, 8)
	cut.lathe(PackedVector2Array([Vector2(0.4, -0.12), Vector2(0.55, 0.0), Vector2(0.55, 0.12)]), Vector3.ZERO, 16)
	cut.lathe(PackedVector2Array([Vector2(0.0, low - 0.3), Vector2(0.26, low - 0.05), Vector2(0.1, low + 0.25), Vector2(0.2, low + 0.6),
			Vector2(0.09, low + 0.9), Vector2(0.16, low + body * 0.55), Vector2(0.07, low + body * 0.7), Vector2(0.2, low + body)]),
			Vector3.ZERO, 12)
	# Three rings of lights, each narrower and higher than the last.
	for tier: Vector3 in [Vector3(1.0, 0.0, 16), Vector3(0.66, 0.36, 12), Vector3(0.34, 0.68, 8)]:
		_ring(cut, fire, r * tier.x, low + body * tier.y, int(tier.z), wide)
	# Strings of crystals from the crown out to the widest ring.
	for i: int in 16:
		var a: float = TAU * i / 16.0
		for k: int in range(1, 13):
			var t: float = k / 13.0
			var out: float = lerpf(0.2, r, t * t * 0.45 + t * 0.55)
			var y: float = lerpf(low + body, low + 0.1, 1.0 - pow(1.0 - t, 1.8))
			cut.crystal(_turn(a, out, y + 0.09), 0.2, 0.045, 0.5)
	cut.crystal(Vector3(0.0, low - 0.25, 0.0), low - 0.25 - foot, r * 0.13)
	cut.show(root, "Crystals", ice, false)
	fire.show(root, "Flames", flame, false)
	return _lamp(root, Vector3(0.0, low + body * 0.3, 0.0))


## A crystal wall lamp at `at`, its back against a wall that `out` points
## away from. Adds to meshes shared by all lamps; returns its light.
static func sconce(parent: Node3D, cut: HallMesh, fire: HallMesh, at: Vector3, out: Vector3) -> OmniLight3D:
	cut.paint(ArchedWall.TRIM)
	var side: Vector3 = out.cross(Vector3.UP)
	cut.crystal(at + out * 0.16 + Vector3.UP * 0.1, 0.7, 0.11)
	for s: float in [-1.0, 0.0, 1.0]:
		var cup: Vector3 = at + out * (0.34 - absf(s) * 0.08) + side * s * 0.26
		cut.lathe(PackedVector2Array([Vector2(0.0, -0.08), Vector2(0.08, 0.0), Vector2(0.09, 0.05)]), cup, 8)
		cut.crystal(cup - Vector3.UP * 0.05, 0.3, 0.035)
		_flame(fire, cup)
	return _lamp(parent, at + out * 0.7 + Vector3.UP * 0.25)


# One ring: a hoop of ice, its candles, and a fringe of long icicles.
static func _ring(cut: HallMesh, fire: HallMesh, r: float, y: float, lights: int, wide: float) -> void:
	cut.lathe(PackedVector2Array([Vector2(r - 0.07, y - 0.09), Vector2(r + 0.08, y - 0.07), Vector2(r + 0.1, y + 0.08), Vector2(r - 0.05, y + 0.1),
			Vector2(r - 0.07, y - 0.09)]), Vector3.ZERO, 40)
	for i: int in lights:
		var a: float = TAU * (i + 0.5) / lights
		var cup: Vector3 = _turn(a, r + 0.12, y + 0.16)
		cut.lathe(PackedVector2Array([Vector2(0.03, -0.12), Vector2(0.1, 0.0), Vector2(0.12, 0.05), Vector2(0.05, 0.05), Vector2(0.05, 0.16)]), cup, 8)
		_flame(fire, cup + Vector3.UP * 0.12)
	var drops: int = lights * 3
	for i: int in drops:
		var a: float = TAU * i / drops
		var long: float = wide * (0.15 if i % 3 == 0 else 0.095)
		cut.crystal(_turn(a, r, y - 0.08), long, 0.03 + wide * 0.006, 0.35)
	for i: int in lights / 2:  # spokes to the stem
		var a: float = TAU * i / (lights / 2.0)
		var way: Vector3 = _turn(a, 1.0, 0.0)
		cut.place = Transform3D(Basis(way.cross(Vector3.UP), Vector3.UP, -way), Vector3.UP * y)
		cut.box(Vector3(0.05, 0.08, r), Vector3(0.0, 0.0, -r * 0.5))
		cut.place = Transform3D.IDENTITY


static func _flame(fire: HallMesh, at: Vector3) -> void:
	fire.lathe(PackedVector2Array([Vector2(0.0, 0.02), Vector2(0.045, 0.09), Vector2(0.03, 0.17), Vector2(0.0, 0.27)]), at, 8)


static func _lamp(parent: Node3D, at: Vector3) -> OmniLight3D:
	var light: OmniLight3D = OmniLight3D.new()
	light.position = at
	light.light_color = Color(0.86, 0.93, 1.0)  # warm flames, but the ice around them turns their light cool
	light.shadow_enabled = false
	parent.add_child(light)
	return light


static func _turn(angle: float, r: float, y: float) -> Vector3:
	return Vector3(sin(angle) * r, y, cos(angle) * r)
