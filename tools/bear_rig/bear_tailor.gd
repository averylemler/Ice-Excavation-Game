extends RefCounted
## Sews what the bears wear round the bear's body, for build_bear_looks.gd:
## the safety vest and the smock (a grid laid round the body and smoothed),
## the hard hat, the beret and the eyelids. Dev tool.

const Ties: GDScript = preload("res://tools/bear_rig/bear_ties.gd")
const ROUND: int = 72
## The middle of the body the clothes go round (x, z).
const AXIS: Vector3 = Vector3(0.0, 0.0, -0.03)
const HEM_THICK: float = 0.012

var _ties: RefCounted = Ties.new()
var _body: TriangleMesh = null


## `body`: corners of the body's triangles, without the arms.
func _init(body: PackedVector3Array) -> void:
	_body = TriangleMesh.new()
	_body.create_from_faces(body)


## A garment from height `hem` to `top` (m), `gap` off the skin, `flare` wider
## at the hem, with `folds` (m) deep folds there.
func garment(hem: float, top: float, gap: float, flare: float, folds: float) -> ArrayMesh:
	var rows: int = ceili((top - hem) / 0.03)
	var far: PackedFloat32Array = PackedFloat32Array()
	for r: int in rows + 1:
		for c: int in ROUND:
			far.append(_reach(lerpf(hem, top, float(r) / rows), TAU * c / ROUND))
	for pass_i: int in 6:
		far = _smooth(far, rows)
	var out: SurfaceTool = SurfaceTool.new()
	out.begin(Mesh.PRIMITIVE_TRIANGLES)
	var points: Array[Vector3] = []
	for r: int in rows + 1:
		var up: float = float(r) / rows
		var low: float = pow(1.0 - up, 1.6)
		for c: int in ROUND + 1:
			var turn: float = TAU * c / ROUND
			var fold: float = (sin(turn * 11.0 + sin(turn * 3.0) * 2.0) + 0.5 * sin(turn * 23.0 + 1.0)) * folds * low
			var reach: float = far[r * ROUND + c % ROUND] + gap + flare * low + fold
			reach -= 0.035 * smoothstep(0.94, 1.0, up)  # tucked in under the scarf
			points.append(AXIS + Vector3(sin(turn) * reach, lerpf(hem, top, up), cos(turn) * reach))
	# The hem turns inward, so the cloth has some thickness.
	for r: int in range(-1, rows + 1):
		for c: int in ROUND + 1:
			var p: Vector3 = points[maxi(r, 0) * (ROUND + 1) + c]
			if r < 0:
				p -= (p - AXIS - Vector3.UP * p.y).normalized() * HEM_THICK
			var turn: float = TAU * c / ROUND
			var around: float = minf(turn, TAU - turn)
			var wide: float = Vector2(p.x - AXIS.x, p.z - AXIS.z).length()
			_corner(out, p, Vector2(turn * 0.45, p.y), Vector2(around * wide, p.y - hem), _ties.call(&"hangs", p) as Dictionary[int, float])
	for r: int in rows + 1:
		for c: int in ROUND:
			var a: int = r * (ROUND + 1) + c
			for i: int in [a, a + ROUND + 1, a + 1, a + 1, a + ROUND + 1, a + ROUND + 2]:
				out.add_index(i)
	return _done(out)


## The hard hat: a dome with a ridge, a brim that is longer in front, and a
## dark band inside.
func hat() -> ArrayMesh:
	var profile: Array[Vector2] = []  # (share of the width, height)
	for i: int in 11:
		var t: float = PI * 0.5 * i / 10.0
		profile.append(Vector2(sin(t), cos(t) * 0.135 + 0.02))
	profile.append_array([Vector2(1.03, 0.012), Vector2(1.17, 0.0), Vector2(1.18, -0.007), Vector2(1.02, -0.002), Vector2(0.97, -0.03)])
	return _turned(profile, func(turn: float, at: Vector2) -> Vector3:
		var ahead: float = cos(turn)
		var brim: float = maxf(at.x - 1.03, 0.0) * (1.0 + 1.3 * maxf(ahead, 0.0))
		var wide: float = minf(at.x, 1.03) + brim
		var p: Vector3 = Vector3(sin(turn) * wide * 0.152, at.y, ahead * wide * 0.185)
		var ridge: float = smoothstep(0.034, 0.018, absf(p.x)) * smoothstep(1.0, 0.85, at.x)
		return p + Vector3(0.0, 0.012 * ridge - 0.02 * brim * maxf(ahead, 0.0), 0.0),
		Vector3(0.0, 1.853, 0.165), Vector3(0.13, 0.0, 0.0), 14)


## The artist's beret: a flat soft disc that hangs to one side.
func beret() -> ArrayMesh:
	var profile: Array[Vector2] = [Vector2(0.0, 0.085), Vector2(0.03, 0.083), Vector2(0.05, 0.062), Vector2(0.3, 0.065), Vector2(0.6, 0.06),
		Vector2(0.85, 0.045), Vector2(1.0, 0.018), Vector2(1.02, -0.005), Vector2(0.93, -0.022), Vector2(0.75, -0.028), Vector2(0.68, -0.05)]
	return _turned(profile, func(turn: float, at: Vector2) -> Vector3:
		var lean: float = maxf(at.x - 0.4, 0.0)
		var ruffle: float = 1.0 + 0.025 * sin(turn * 7.0) * at.x + 0.02 * sin(turn * 13.0 + 1.0) * at.x
		var p: Vector3 = Vector3(sin(turn) * at.x * 0.215 * ruffle, at.y, cos(turn) * at.x * 0.205 * ruffle)
		var droop: float = maxf(p.x, 0.0) * lean
		return p + Vector3(0.028, -0.55 * droop, 0.0),
		Vector3(0.012, 1.885, 0.165), Vector3(0.1, 0.0, -0.17), 99)


## Adds the eyelids, open, to `out`: half shells tied to the LIDS bones that
## slide down over the eyes. `add`: called with each corner's
## place, normal, and bone.
func lids(add: Callable) -> void:
	const SEGMENTS: int = 10
	const SIZE: float = 0.0305
	for s: int in 2:
		var eye: Vector3 = BearSkin.joint(BearSkin.EYE, s) - Vector3(0.0, 0.0, 0.008)
		for a: int in SEGMENTS:
			for b: int in SEGMENTS:
				var ring: Array[Vector3] = []
				for step: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1)]:
					var round_x: float = PI * float(a + step.x) / SEGMENTS
					var over: float = PI * float(b + step.y) / SEGMENTS
					# Half a ball with its rim level: closed it would face forward.
					ring.append(Vector3(cos(round_x), sin(round_x) * sin(over), sin(round_x) * cos(over)))
				for k: int in [0, 1, 2, 0, 2, 3]:
					add.call(eye + ring[k] * SIZE, ring[k], BearSkin.LIDS[s])


## Lays the back half of the apron's belt round the body, from buckle to
## buckle. `add`: called with each corner's place and normal.
func belt(add: Callable) -> void:
	const STEPS: int = 36
	const FROM: float = deg_to_rad(118.0)
	const GAP: float = 0.034
	var far: PackedFloat32Array = PackedFloat32Array()
	for c: int in STEPS + 1:
		far.append(_reach(0.71, lerpf(FROM, TAU - FROM, float(c) / STEPS)) + GAP)
	for pass_i: int in 4:  # leather doesn't follow every dent
		for c: int in range(1, STEPS):
			far[c] = maxf(far[c], (far[c - 1] + far[c + 1]) * 0.5)
	# Across the strap: (height, how far out), with rounded edges.
	var across: Array[Vector2] = [Vector2(-0.027, -0.016), Vector2(-0.025, 0.0), Vector2(0.0, 0.004), Vector2(0.025, 0.0), Vector2(0.027, -0.016)]
	for c: int in STEPS:
		for r: int in across.size() - 1:
			var ring: Array[Vector3] = []
			var out: Array[Vector3] = []
			for step: Vector2i in [Vector2i(0, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(1, 0)]:
				var along: float = float(c + step.x) / STEPS
				var turn: float = lerpf(FROM, TAU - FROM, along)
				var side: Vector3 = Vector3(sin(turn), 0.0, cos(turn))
				var spot: Vector2 = across[r + step.y]
				var up: float = 0.685 + 0.035 * smoothstep(0.0, 0.25, minf(along, 1.0 - along))
				ring.append(AXIS + side * (far[c + step.x] + spot.y) + Vector3.UP * (up + spot.x))
				out.append((side + Vector3.UP * signf(spot.x) * (0.3 if absf(spot.x) < 0.026 else 1.5)).normalized())
			for k: int in [0, 1, 2, 0, 2, 3]:
				add.call(ring[k], out[k])


# Distance from the axis to the skin at height `y`, seen in direction `turn`.
func _reach(y: float, turn: float) -> float:
	var out: Vector3 = Vector3(sin(turn), 0.0, cos(turn))
	var middle: Vector3 = AXIS + Vector3.UP * y
	var hit: Dictionary = _body.intersect_ray(middle + out * 1.5, -out)
	return maxf(((hit["position"] as Vector3) - middle).dot(out), 0.05) if not hit.is_empty() else 0.2


func _smooth(far: PackedFloat32Array, rows: int) -> PackedFloat32Array:
	var out: PackedFloat32Array = far.duplicate()
	for r: int in rows + 1:
		for c: int in ROUND:
			var near: float = far[r * ROUND + (c + 1) % ROUND] + far[r * ROUND + (c + ROUND - 1) % ROUND]
			near += far[maxi(r - 1, 0) * ROUND + c] + far[mini(r + 1, rows) * ROUND + c]
			# Cloth spans hollows, so it only gives way a little.
			var even: float = lerpf(far[r * ROUND + c], near * 0.25, 0.6)
			out[r * ROUND + c] = maxf(even, far[r * ROUND + c] - 0.004)
	return out


# A shape turned round its middle, put at `at` on the head. From ring `band`
# on it is the dark band inside.
func _turned(profile: Array[Vector2], shape: Callable, at: Vector3, tilt: Vector3, band: int) -> ArrayMesh:
	const AROUND: int = 48
	var out: SurfaceTool = SurfaceTool.new()
	out.begin(Mesh.PRIMITIVE_TRIANGLES)
	var put: Transform3D = Transform3D(Basis.from_euler(tilt), at)
	for r: int in profile.size():
		for c: int in AROUND + 1:
			var p: Vector3 = put * (shape.call(TAU * c / AROUND, profile[r]) as Vector3)
			_corner(out, p, Vector2(p.x + p.z, p.y + p.z), Vector2(1.0 if r >= band else 0.0, 0.0), {BearSkin.HEAD: 1.0} as Dictionary[int, float])
	for r: int in profile.size() - 1:
		for c: int in AROUND:
			var a: int = r * (AROUND + 1) + c
			for i: int in [a, a + 1, a + AROUND + 1, a + 1, a + AROUND + 2, a + AROUND + 1]:
				out.add_index(i)
	return _done(out)


func _corner(out: SurfaceTool, p: Vector3, uv: Vector2, uv2: Vector2, shares: Dictionary[int, float]) -> void:
	var tied: Array = Ties.call(&"four", shares)
	out.set_uv(uv)
	out.set_uv2(uv2)
	out.set_bones(tied[0] as PackedInt32Array)
	out.set_weights(tied[1] as PackedFloat32Array)
	out.set_smooth_group(0)
	out.add_vertex(p)


func _done(out: SurfaceTool) -> ArrayMesh:
	out.generate_normals()
	return out.commit()
