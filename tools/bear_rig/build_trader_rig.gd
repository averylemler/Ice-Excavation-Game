extends SceneTree
## Turns the trader's Tripo model, which is one solid piece, into a mesh with
## bones: cuts each arm loose from the body along the armpit, closes the
## body, makes the arms round, and ties every point to the bones of BearSkin. Run it
## again when the Tripo model changes:
##   godot --headless --path . -s res://tools/bear_rig/build_trader_rig.gd
## then import the project (--import) and run build_bear_looks.gd. Dev tool.
## Writes polar_bear_trader_rig.res beside this script and
## polar_bear_trader_rig_color.jpg in assets/village/polar_bear_trader/.

const Fur: GDScript = preload("res://tools/bear_rig/bear_fur.gd")
const RoundArm: GDScript = preload("res://tools/bear_rig/round_arm.gd")
const MODEL: String = "res://levels/props/polar_bear_model.tscn"
const OUT: String = "res://tools/bear_rig/polar_bear_trader_rig.res"
const OUT_COLORS: String = "res://assets/village/polar_bear_trader/polar_bear_trader_rig_color.jpg"
## Up to PAW_TOP (m) a point belongs to its paw; above HIP to the body. Within
## MIDDLE of the middle both paws pull (the apron).
const PAW_TOP: float = 0.13
const HIP: float = 0.52
const MIDDLE: float = 0.09
## Points this near the paw's tip along the surface (m) are the forearm.
const FOREARM: float = 0.42
## How thick the arm is (m), and the plane beside the chest where it starts.
const THICK: float = 0.29
const CHEST: float = 0.35
## How far the patch on the body stands out in its middle (m).
const BULGE: float = 0.08
## Loose parts with fewer points than this near the paw are claws.
const CLAW_POINTS: int = 133
const CLAW_REACH: float = 0.17
## Edges longer than this (m) near the arms are split, so elbows bend round.
const FINE: float = 0.05
## Fur that was hidden behind the arm is brown: it is painted light, fading out
## toward the paw pads (between these distances from the tip).
const PADS: float = 0.11
const PADS_END: float = 0.18

var _points: PackedVector3Array  # every corner of every triangle, in bear space
var _normals: PackedVector3Array
var _uvs: PackedVector2Array
var _weld: PackedInt32Array  # corner -> welded point
var _at: PackedVector3Array  # welded points
var _next: Array[Dictionary] = []  # welded point -> {neighbour: true}
var _part: PackedInt32Array  # welded point -> loose part
var _fur: Fur = null
var _round: Array[RoundArm] = [RoundArm.new(0), RoundArm.new(1)]


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var model: Node3D = (load(MODEL) as PackedScene).instantiate() as Node3D
	var view: MeshInstance3D = model.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	var to_bear: Transform3D = Transform3D(Basis.from_scale(Vector3.ONE * BearSkin.BUILT_SCALE), Vector3.ZERO) * BearSkin.within(view, model)
	var st: SurfaceTool = SurfaceTool.new()
	st.create_from(view.mesh, 0)
	st.deindex()
	var arrays: Array = st.commit_to_arrays()
	_points = to_bear * (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array)
	_uvs = arrays[Mesh.ARRAY_TEX_UV]
	for n: Vector3 in arrays[Mesh.ARRAY_NORMAL]:
		_normals.append((to_bear.basis * n).normalized())
	for i: int in 2:
		_split_long_edges()
	_weld_points()
	_fur = Fur.new((view.get_active_material(0) as BaseMaterial3D).albedo_texture.get_image())
	var arms: Array[PackedFloat32Array] = [_arm_field(0), _arm_field(1)]
	var out: SurfaceTool = SurfaceTool.new()
	out.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cuts: Array[Array] = [[], []]
	for t: int in _points.size() / 3:
		_cut(out, t * 3, arms, cuts)
	for s: int in 2:
		_close(out, cuts[s])
		for corner: Array in _round[s].tube():
			_corner(out, corner[0] as Vector3, corner[1] as Vector3, _fur.spot(corner[2] as Vector2), s + 1)
	out.index()
	out.generate_tangents()
	var mesh: ArrayMesh = out.commit()
	_fur.colors.save_jpg(OUT_COLORS, 0.92)
	print("%d triangles, saved: %s" % [mesh.surface_get_array_index_len(0) / 3, error_string(ResourceSaver.save(mesh, OUT, ResourceSaver.FLAG_COMPRESS))])
	model.free()
	quit()


# Splits every long edge near an arm in half (both triangles on it agree).
func _split_long_edges() -> void:
	var points: PackedVector3Array = PackedVector3Array()
	var normals: PackedVector3Array = PackedVector3Array()
	var uvs: PackedVector2Array = PackedVector2Array()
	for t: int in range(0, _points.size(), 3):
		var ring: Array[Array] = []  # corners and split edges, in order: [point, normal, uv, is a middle]
		for k: int in 3:
			var i: int = t + k
			var j: int = t + (k + 1) % 3
			ring.append([_points[i], _normals[i], _uvs[i], false])
			var middle: Vector3 = (_points[i] + _points[j]) * 0.5
			var near: float = Vector3(absf(middle.x), middle.y, middle.z).distance_to(BearSkin.ELBOW)
			if _points[i].distance_to(_points[j]) > FINE and near < 0.55:
				ring.append([middle, (_normals[i] + _normals[j]).normalized(), (_uvs[i] + _uvs[j]) * 0.5, true])
		var triangles: Array[Array] = []
		if ring.size() == 6:
			triangles = [[0, 1, 5], [1, 2, 3], [3, 4, 5], [1, 3, 5]]
		else:  # a fan from a split edge keeps the pieces from being slivers
			var from: int = 0
			for r: int in ring.size():
				from = r if (ring[r][3] as bool) else from
			for r: int in range(1, ring.size() - 1):
				triangles.append([from, (from + r) % ring.size(), (from + r + 1) % ring.size()])
		for tri: Array in triangles:
			for r: int in tri:
				points.append(ring[r][0] as Vector3)
				normals.append(ring[r][1] as Vector3)
				uvs.append(ring[r][2] as Vector2)
	_points = points
	_normals = normals
	_uvs = uvs


func _weld_points() -> void:
	var seen: Dictionary[Vector3i, int] = {}
	for p: Vector3 in _points:
		var key: Vector3i = Vector3i((p * 5000.0).round())
		if not seen.has(key):
			seen[key] = _at.size()
			_at.append(p)
			_next.append({})
		_weld.append(seen[key])
	for i: int in _weld.size():
		var after: int = _weld[i - 2 if i % 3 == 2 else i + 1]
		_next[_weld[i]][after] = true
		_next[after][_weld[i]] = true
	_part.resize(_at.size())
	_part.fill(-1)
	for start: int in _at.size():
		var todo: PackedInt32Array = [start] if _part[start] < 0 else []
		while not todo.is_empty():
			var p: int = todo[-1]
			todo.resize(todo.size() - 1)
			if _part[p] >= 0:
				continue
			_part[p] = start
			for n: int in _next[p]:
				if _part[n] < 0:
					todo.append(n)


# How far inside arm `s` (0: x below 0) each welded point is (m; below 0:
# outside). Also paints the fur that was hidden.
func _arm_field(s: int) -> PackedFloat32Array:
	var hand: Vector3 = BearSkin.joint(BearSkin.HAND, s)
	var body: int = _part[_nearest(Vector3(0.0, 0.9, -0.55), -1)]  # the bear itself: its back
	var tip: int = _nearest(hand + Vector3(0.0, 0.0, 0.08), body)
	var far: PackedFloat32Array = _along_surface(tip)
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(_at.size())
	var sizes: Dictionary[int, int] = {}
	for p: int in _part:
		sizes[p] = sizes.get(p, 0) + 1
	var a: Vector3 = BearSkin.joint(BearSkin.SHOULDER, s)
	var b: Vector3 = BearSkin.joint(BearSkin.ELBOW, s)
	for i: int in _at.size():
		var p: Vector3 = _at[i]
		if _part[i] != body:
			out[i] = 1.0 if sizes[_part[i]] < CLAW_POINTS and _at[_part[i]].distance_to(hand) < CLAW_REACH else -1.0
			continue
		var t: float = clampf((p - a).dot(b - a) / (b - a).length_squared(), 0.0, 1.0)
		var upper: float = minf(THICK - _beside(p, a.lerp(b, t)), p.x * signf(hand.x) - CHEST)
		out[i] = maxf(upper, FOREARM - far[i] if is_finite(far[i]) else -1.0)
	for t: int in range(0, _points.size(), 3):
		if _part[_weld[t]] == body:
			var share: Array[float] = []
			for k: int in 3:
				var w: int = _weld[t + k]
				share.append(smoothstep(-0.12, -0.04, out[w]) * smoothstep(PADS, PADS_END, far[w]))
			if share.max() > 0.0:
				_fur.paint([_uvs[t], _uvs[t + 1], _uvs[t + 2]], share)
	return out


# Distance from `p` to the arm's middle; how far it sticks out sideways (the
# fur on the outside) doesn't count.
func _beside(p: Vector3, middle: Vector3) -> float:
	var off: Vector3 = p - middle
	return Vector3(minf(off.x * signf(middle.x), 0.0), off.y, off.z).length()


# Adds the triangle at corner `t`, cut in two where the edge of an arm runs
# through it. Notes the cut in `cuts` as [point, point], in the arm's order.
func _cut(out: SurfaceTool, t: int, arms: Array[PackedFloat32Array], cuts: Array[Array]) -> void:
	for s: int in 2:
		var inside: Array[float] = []
		for k: int in 3:
			inside.append(arms[s][_weld[t + k]])
		if inside.max() <= 0.0:
			continue
		var arm: Array[Array] = []
		var body: Array[Array] = []
		var edge: Array[Array] = []
		for k: int in 3:
			var n: int = (k + 1) % 3
			(arm if inside[k] > 0.0 else body).append([_points[t + k], _normals[t + k], _uvs[t + k], inside[k]])
			if (inside[k] > 0.0) != (inside[n] > 0.0):
				var at: float = inside[k] / (inside[k] - inside[n])
				var cut: Array = [_points[t + k].lerp(_points[t + n], at), _normals[t + k].lerp(_normals[t + n], at).normalized(), _uvs[t + k].lerp(_uvs[t + n], at), 0.0]
				arm.append(cut)
				body.append(cut)
				edge.append(cut + [inside[k] > 0.0])
		_fan(out, arm, s + 1)
		_fan(out, body, 0)
		if edge.size() == 2:
			var leaves: int = 0 if (edge[0][4] as bool) else 1  # where the outline leaves the arm
			cuts[s].append([edge[leaves][0], edge[1 - leaves][0]])
		return
	_fan(out, [[_points[t], _normals[t], _uvs[t], 0.0], [_points[t + 1], _normals[t + 1], _uvs[t + 1], 0.0], [_points[t + 2], _normals[t + 2], _uvs[t + 2], 0.0]], 0)


# Adds an outline of 3 or 4 corners. Skin of an arm that was hidden is left
# out: the tube shows there.
func _fan(out: SurfaceTool, ring: Array[Array], side: int) -> void:
	for i: int in range(1, ring.size() - 1):
		var middle: Vector3 = ((ring[0][0] as Vector3) + (ring[i][0] as Vector3) + (ring[i + 1][0] as Vector3)) / 3.0
		if side > 0 and _round[side - 1].covers(middle) and (_round[side - 1].is_inner(middle) or _fur.is_dark([ring[0][2] as Vector2, ring[i][2] as Vector2, ring[i + 1][2] as Vector2])):
			continue
		for corner: Array in [ring[0], ring[i], ring[i + 1]]:
			var skin: Array[Vector3] = [corner[0] as Vector3, corner[1] as Vector3]
			if side > 0:
				skin = _round[side - 1].fit(skin[0], skin[1], corner[3] as float)
			_corner(out, skin[0], skin[1], corner[2] as Vector2, side)


func _nearest(to: Vector3, part: int) -> int:
	var best: int = -1
	for i: int in _at.size():
		if (part < 0 or _part[i] == part) and (best < 0 or _at[i].distance_squared_to(to) < _at[best].distance_squared_to(to)):
			best = i
	return best


# Distance from point `from` along the surface to the points of the forearm.
func _along_surface(from: int) -> PackedFloat32Array:
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(_at.size())
	out.fill(INF)
	out[from] = 0.0
	var todo: Array[int] = [from]
	while not todo.is_empty():
		var p: int = todo.pop_front()
		for n: int in _next[p]:
			var d: float = out[p] + _at[p].distance_to(_at[n])
			if d < out[n] - 0.0001 and d < FOREARM:
				out[n] = d
				todo.append(n)
	return out


# Adds a corner, tied to the bones. `side`: 0 body, 1 or 2 an arm.
func _corner(out: SurfaceTool, p: Vector3, normal: Vector3, uv: Vector2, side: int) -> void:
	var weights: PackedFloat32Array = [1.0, 0.0, 0.0, 0.0]
	var bones: PackedInt32Array = [BearSkin.BODY, 0, 0, 0]
	var s: int = side - 1 if side > 0 else 0 if p.x < 0.0 else 1
	# On top of the shoulder arm and body stay joined: both pull the same there.
	var top: float = smoothstep(1.2, 1.36, p.y)
	var shared: float = smoothstep(0.24, 0.5, absf(p.x))
	var arm: float = lerpf(1.0 if side > 0 else 0.0, shared, top)
	if side == 0 and p.y < HIP:
		var paw: float = 1.0 - smoothstep(PAW_TOP, HIP, p.y)
		var right: float = smoothstep(-MIDDLE, MIDDLE, p.x)
		bones = [BearSkin.BODY, BearSkin.PAWS[0], BearSkin.PAWS[1], 0]
		weights = [1.0 - paw, paw * (1.0 - right), paw * right, 0.0]
	elif arm > 0.0:
		var elbow: Vector3 = BearSkin.joint(BearSkin.ELBOW, s)
		var toward: Vector3 = ((BearSkin.joint(BearSkin.HAND, s) - elbow).normalized() - (BearSkin.joint(BearSkin.SHOULDER, s) - elbow).normalized()).normalized()
		var lower: float = smoothstep(-0.08, 0.1, (p - elbow).dot(toward))
		bones = [BearSkin.BODY, BearSkin.UPPER[s], BearSkin.LOWER[s], BearSkin.TWIST[s]]
		var shoulder: Vector3 = BearSkin.joint(BearSkin.SHOULDER, s)
		var twist: float = smoothstep(0.0, 0.9, (p - shoulder).dot(elbow - shoulder) / (elbow - shoulder).length_squared())
		weights = [1.0 - arm, arm * (1.0 - lower) * (1.0 - twist), arm * lower, arm * (1.0 - lower) * twist]
	out.set_normal(normal)
	out.set_uv(uv)
	out.set_bones(bones)
	out.set_weights(weights)
	out.add_vertex(p)


# Closes the hole an arm leaves in the body with a rounded patch of fur.
func _close(out: SurfaceTool, cut: Array) -> void:
	var middle: Vector3 = Vector3.ZERO
	for edge: Array in cut:
		middle += edge[0] as Vector3
	middle /= cut.size()
	for edge: Array in cut:
		_patch(out, edge[0] as Vector3, edge[1] as Vector3, middle, Vector3(signf(middle.x) * BULGE, 0.0, 0.0))
	print("cut %d edges around %v" % [cut.size(), middle])


# A strip of a dome from the edge a-b to `middle`, `bulge` high.
func _patch(out: SurfaceTool, a: Vector3, b: Vector3, middle: Vector3, bulge: Vector3) -> void:
	const RINGS: int = 3
	for r: int in RINGS:
		var corners: Array[Vector3] = []
		for spot: Array in [[a, r], [b, r], [b, r + 1], [a, r + 1]]:
			var t: float = float(spot[1] as int) / RINGS
			corners.append((spot[0] as Vector3).lerp(middle, t) + bulge * sin(t * PI * 0.5))
		var fur: Array[Vector2] = _fur.place(corners.slice(0, 3))
		fur.append(_fur.place([corners[0], corners[2], corners[3]])[2])
		for k: int in [0, 1, 2, 0, 2, 3]:
			var rim: Vector3 = (corners[k] - middle).normalized()
			_corner(out, corners[k], (bulge.normalized() + rim * (1.0 - float(r + (1 if k > 1 else 0)) / RINGS)).normalized(), fur[k], 0)
