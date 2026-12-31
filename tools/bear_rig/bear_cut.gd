extends RefCounted
## The trader's model taken apart, for build_bear_looks.gd: every corner of
## its triangles with the part it belongs to (the bear, its claws and eyes,
## the scarf, the apron), cut finer where fur has to bend, and with the
## painted-on fur ironed out of the shape. Dev tool.

## Edges longer than this (m) are split, so the fur bends round; and near the
## eyes and the nose, where skin and fur meet.
const FINE: float = 0.085
const FACE_FINE: float = 0.011
## The model stands this far beside the middle (m).
const OFF_MIDDLE: Vector3 = Vector3(0.0097, 0.0, 0.0)
const SMOOTHING: int = 10
## Loose parts by size (points): the eyes, and the claws (up to this).
const EYE_POINTS: int = 222
const CLAW_POINTS: int = 191
## A spot on the apron's side strap, for its colour.
const LEATHER: Vector3 = Vector3(0.475, 0.675, -0.03)
enum Part { BEAR, HARD, EYES, SCARF, APRON }

var at: PackedVector3Array = PackedVector3Array()
var uv: PackedVector2Array = PackedVector2Array()
var normal: PackedVector3Array = PackedVector3Array()
## corner -> {arm bone: share}
var pull: Array[Dictionary] = []
## corner -> Part
var kind: PackedInt32Array = PackedInt32Array()
## The model's colour picture.
var colors: Image = null
var _leather: int = -1


## Reads the corners of the rig, and which part each belongs to.
func read(mesh: ArrayMesh) -> void:
	var a: Array = mesh.surface_get_arrays(0)
	var bones: PackedInt32Array = a[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
	for i: int in a[Mesh.ARRAY_INDEX] as PackedInt32Array:
		at.append((a[Mesh.ARRAY_VERTEX] as PackedVector3Array)[i] + OFF_MIDDLE)
		uv.append((a[Mesh.ARRAY_TEX_UV] as PackedVector2Array)[i])
		normal.append((a[Mesh.ARRAY_NORMAL] as PackedVector3Array)[i])
		var arm: Dictionary[int, float] = {}
		for k: int in range(i * 4, i * 4 + 4):
			if bones[k] >= BearSkin.UPPER[0] and weights[k] > 0.0:
				arm[bones[k]] = weights[k]
		pull.append(arm)
	var weld: PackedInt32Array = _weld()
	var group: PackedInt32Array = PackedInt32Array(range(weld.size()))
	for t: int in range(0, weld.size(), 3):
		for k: int in [1, 2]:
			group[_root(group, weld[t + k])] = _root(group, weld[t])
	var sizes: Dictionary[int, int] = {}
	var low: Dictionary[int, float] = {}
	var red: Dictionary[int, float] = {}
	for t: int in range(0, weld.size(), 3):
		var g: int = _root(group, weld[t])
		sizes[g] = sizes.get(g, 0) + 1
		low[g] = minf(low.get(g, INF) as float, at[t].y)
		var c: Color = pixel(uv[t])
		red[g] = (red.get(g, 0.0) as float) + c.r - c.g * 2.0 - 0.13  # the straps are reddish too
	var bear: int = sizes.keys().reduce(func(x: int, y: int) -> int: return x if sizes[x] > sizes[y] else y)
	var tube: int = 1040
	for i: int in weld.size():
		var g: int = _root(group, weld[i])
		var spot: Vector3 = at[g]
		var part: Part = Part.APRON
		if g == bear or sizes[g] == tube:
			part = Part.BEAR
		elif sizes[g] == EYE_POINTS and low[g] > 1.6:
			part = Part.EYES
		elif low[g] < 0.03 or (sizes[g] <= CLAW_POINTS and Vector3(absf(spot.x), spot.y, spot.z).distance_to(BearSkin.HAND) < 0.17):
			part = Part.HARD
		elif red[g] > 0.0:
			part = Part.SCARF
		kind.append(part)
	for part: String in Part:
		print("%s: %d triangles" % [part, kind.count(Part[part] as int) / 3])


## Adds a corner of leather to the apron, coloured like its side straps.
func add_leather(p: Vector3, out: Vector3) -> void:
	if _leather < 0:
		for i: int in at.size():
			var near: float = at[i].distance_squared_to(LEATHER)
			if kind[i] == Part.APRON and (_leather < 0 or near < at[_leather].distance_squared_to(LEATHER)):
				_leather = i
	at.append(p)
	uv.append(uv[_leather] + Vector2(p.x, p.y) * 0.004)
	normal.append(out)
	pull.append({} as Dictionary[int, float])
	kind.append(Part.APRON)


# Longest edge wanted at `p`.
func _fine(p: Vector3) -> float:
	var side: Vector3 = Vector3(absf(p.x), p.y, p.z)
	var face: bool = side.distance_to(BearSkin.EYE) < 0.05 or p.distance_to(Vector3(0.0, 1.66, 0.55)) < 0.085
	return FACE_FINE if face else FINE


## Splits the long edges of the bear in half (both triangles on one agree).
func split() -> void:
	var from: Array[int] = []
	var to: Array[int] = []  # each new corner lies in the middle of from and to
	for t: int in range(0, at.size(), 3):
		var ring: Array[Vector2i] = []
		for k: int in 3:
			var i: int = t + k
			var j: int = t + (k + 1) % 3
			ring.append(Vector2i(i, i))
			if kind[t] in [Part.BEAR, Part.APRON] and at[i].distance_to(at[j]) > _fine((at[i] + at[j]) * 0.5):
				ring.append(Vector2i(i, j))
		var start: int = 0
		for r: int in ring.size():
			start = r if ring[r].x != ring[r].y else start
		var fans: Array[Array] = [[0, 1, 5], [1, 2, 3], [3, 4, 5], [1, 3, 5]]
		if ring.size() < 6:
			fans.clear()
			for r: int in range(1, ring.size() - 1):
				fans.append([start, (start + r) % ring.size(), (start + r + 1) % ring.size()])
		for fan: Array in fans:
			for r: int in fan:
				from.append(ring[r].x)
				to.append(ring[r].y)
	var new_at: PackedVector3Array = PackedVector3Array()
	var new_uv: PackedVector2Array = PackedVector2Array()
	var new_normal: PackedVector3Array = PackedVector3Array()
	var new_pull: Array[Dictionary] = []
	var new_kind: PackedInt32Array = PackedInt32Array()
	for i: int in from.size():
		new_at.append((at[from[i]] + at[to[i]]) * 0.5)
		new_uv.append((uv[from[i]] + uv[to[i]]) * 0.5)
		new_normal.append((normal[from[i]] + normal[to[i]]).normalized())
		new_kind.append(kind[from[i]])
		var arm: Dictionary[int, float] = {}
		for bone: int in pull[from[i]]:
			arm[bone] = pull[from[i]][bone] * 0.5
		for bone: int in pull[to[i]]:
			arm[bone] = (arm.get(bone, 0.0) as float) + (pull[to[i]][bone] as float) * 0.5
		new_pull.append(arm)
	at = new_at
	uv = new_uv
	normal = new_normal
	pull = new_pull
	kind = new_kind


## Irons the bear out where fur will grow (the model has spikes of fur, and the
## apron's belt, in its shape), and works out its normals again.
func smooth() -> void:
	var weld: PackedInt32Array = _weld()
	var next: Dictionary[int, Dictionary] = {}
	for i: int in weld.size():
		if kind[i] == Part.BEAR:
			var after: int = weld[i - 2 if i % 3 == 2 else i + 1]
			(next.get_or_add(weld[i], {}) as Dictionary)[after] = true
			(next.get_or_add(after, {}) as Dictionary)[weld[i]] = true
	for pass_i: int in SMOOTHING * 2:
		var strength: float = 0.5 if pass_i % 2 == 0 else -0.52  # in and out: it doesn't shrink
		var moved: Dictionary[int, Vector3] = {}
		for p: int in next:
			var middle: Vector3 = Vector3.ZERO
			for n: int in next[p]:
				middle += at[n]
			var belt: float = smoothstep(0.14, 0.06, absf(at[p].y - 0.68))
			moved[p] = at[p].lerp(middle / next[p].size(), (strength if strength > 0.0 else strength * (1.0 - belt)) * _plain(at[p]))
		for p: int in moved:
			at[p] = moved[p]
	for pass_i: int in 40:  # the chest, where the arms were cut off
		var flat: Dictionary[int, Vector3] = {}
		for p: int in next:
			var there: float = smoothstep(0.16, 0.24, absf(at[p].x)) * smoothstep(0.25, 0.18, absf(at[p].y - 1.0)) * smoothstep(0.9, 0.3, on_arm(p))
			if there > 0.0:
				var middle: Vector3 = Vector3.ZERO
				for n: int in next[p]:
					middle += at[n]
				flat[p] = at[p].lerp(middle / next[p].size(), 0.6 * there)
		for p: int in flat:
			at[p] = flat[p]
	var normals: Dictionary[int, Vector3] = {}
	for t: int in range(0, weld.size(), 3):
		if kind[t] == Part.BEAR:
			for k: int in 3:
				at[t + k] = at[weld[t + k]]
			var face: Vector3 = (at[t + 2] - at[t]).cross(at[t + 1] - at[t])
			for k: int in 3:
				normals[weld[t + k]] = (normals.get(weld[t + k], Vector3.ZERO) as Vector3) + face
	for i: int in weld.size():
		if kind[i] == Part.BEAR:
			normal[i] = normals[weld[i]].normalized()


# How much of the shape at `p` is only fur (0..1): not the face, hands and feet.
func _plain(p: Vector3) -> float:
	var hand: float = Vector3(absf(p.x), p.y, p.z).distance_to(BearSkin.HAND + Vector3(0.0, 0.0, 0.04))
	return smoothstep(1.62, 1.45, p.y) * smoothstep(0.08, 0.18, p.y) * smoothstep(0.11, 0.2, hand)


## Puts a ball of furry skin inside each shoulder, so there is no gap to see
## through between the arm and the chest.
func fill_shoulders() -> void:
	const SIZE: Vector3 = Vector3(0.135, 0.15, 0.185)
	var ball: SphereMesh = SphereMesh.new()
	ball.radius = 1.0
	ball.height = 2.0
	ball.radial_segments = 20
	ball.rings = 10
	for s: int in 2:
		for p: Vector3 in ball.get_faces():
			at.append(BearSkin.joint(BearSkin.SHOULDER, s) + p * SIZE)
			normal.append((p / SIZE).normalized())
			uv.append(Vector2.ZERO)
			kind.append(Part.BEAR)
			pull.append({BearSkin.UPPER[s]: 0.45} as Dictionary[int, float])


## Tucks the edges of the arms' skin into the round tube under it, so no
## loose edge shows when an arm is up.
func tuck() -> void:
	const IN: float = 0.68
	var weld: PackedInt32Array = _weld()
	var edges: Dictionary[Vector2i, int] = {}
	var arm: Dictionary[int, bool] = {}
	for t: int in range(0, at.size(), 3):
		if kind[t] == Part.BEAR and on_arm(t) + on_arm(t + 1) + on_arm(t + 2) > 1.5:
			arm[t] = true
			for k: int in 3:
				var a: int = weld[t + k]
				var b: int = weld[t + (k + 1) % 3]
				var edge: Vector2i = Vector2i(mini(a, b), maxi(a, b))
				edges[edge] = edges.get(edge, 0) + 1
	var loose: Dictionary[int, bool] = {}
	for edge: Vector2i in edges:
		if edges[edge] == 1:
			loose[edge.x] = true
			loose[edge.y] = true
	var moved: Dictionary[int, Vector3] = {}
	for i: int in loose:
		var s: int = 0 if at[i].x < 0.0 else 1
		var elbow: Vector3 = BearSkin.joint(BearSkin.ELBOW, s)
		var upper: Vector3 = Geometry3D.get_closest_point_to_segment(at[i], BearSkin.joint(BearSkin.SHOULDER, s), elbow)
		var lower: Vector3 = Geometry3D.get_closest_point_to_segment(at[i], elbow, BearSkin.joint(BearSkin.HAND, s))
		var middle: Vector3 = upper if at[i].distance_to(upper) < at[i].distance_to(lower) else lower
		moved[i] = at[i].lerp(middle.lerp(at[i], IN), smoothstep(1.12, 1.02, at[i].y))
	for t: int in arm:
		for i: int in range(t, t + 3):
			at[i] = moved.get(weld[i], at[i])


## How much of corner `i` belongs to an arm (0..1).
func on_arm(i: int) -> float:
	var out: float = 0.0
	for bone: int in pull[i]:
		out += pull[i][bone] as float
	return out


## The colour of the picture at `spot`.
func pixel(spot: Vector2) -> Color:
	var size: Vector2i = colors.get_size()
	return colors.get_pixelv(Vector2i(spot * Vector2(size)).clamp(Vector2i.ZERO, size - Vector2i.ONE))


## The corners of one part.
func corners(part: Part) -> PackedVector3Array:
	var out: PackedVector3Array = PackedVector3Array()
	for i: int in at.size():
		if kind[i] == part:
			out.append(at[i])
	return out


func _root(group: PackedInt32Array, i: int) -> int:
	while group[i] != i:
		i = group[i]
	return i


# corner -> the first corner at the same place
func _weld() -> PackedInt32Array:
	var seen: Dictionary[Vector3i, int] = {}
	var out: PackedInt32Array = PackedInt32Array()
	for i: int in at.size():
		out.append(seen.get_or_add(Vector3i((at[i] * 5000.0).round()), i) as int)
	return out
