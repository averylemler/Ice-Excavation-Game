extends SceneTree
## Makes every bear's body, fur and clothes from the mesh build_trader_rig.gd
## cut out of the trader's Tripo model: takes the scarf and the apron off (the
## whole bear is there underneath), smooths the painted-on fur away, ties
## everything to the bones of BearSkin and combs real fur. Run it after that
## tool, or after changing bear_ties.gd or bear_tailor.gd:
##   godot --headless --path . -s res://tools/bear_rig/build_bear_looks.gd
## Dev tool. Writes bear_*.res in assets/village/bear/.

const Ties: GDScript = preload("res://tools/bear_rig/bear_ties.gd")
const Cut: GDScript = preload("res://tools/bear_rig/bear_cut.gd")
const Tailor: GDScript = preload("res://tools/bear_rig/bear_tailor.gd")
const RIG: String = "res://tools/bear_rig/polar_bear_trader_rig.res"
## Triangles of one layer of fur, close by and further away.
const NEAR_FUR: int = 14000
const FAR_FUR: int = 4500

var _bear: Cut = Cut.new()
var _ties: RefCounted = Ties.new()


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_bear.colors = BearSkin.COLORS.get_image()
	if _bear.colors.is_compressed():
		_bear.colors.decompress()
	_bear.read(load(RIG) as ArrayMesh)
	for i: int in 4:
		_bear.split()
	_bear.smooth()
	_bear.tuck()
	_bear.fill_shoulders()
	var torso: PackedVector3Array = PackedVector3Array()
	for t: int in range(0, _bear.at.size(), 3):
		if _bear.kind[t] == Cut.Part.BEAR and _bear.on_arm(t) + _bear.on_arm(t + 1) + _bear.on_arm(t + 2) < 0.6:
			torso.append_array([_bear.at[t], _bear.at[t + 1], _bear.at[t + 2]])
	var tailor: RefCounted = Tailor.new(torso)
	var vest: ArrayMesh = tailor.call(&"garment", 0.62, 1.5, 0.034, 0.012, 0.004)
	var smock: ArrayMesh = tailor.call(&"garment", 0.36, 1.5, 0.036, 0.05, 0.014)
	_save("vest", vest)
	_save("smock", smock)
	var hat: ArrayMesh = tailor.call(&"hat") as ArrayMesh
	var beret: ArrayMesh = tailor.call(&"beret") as ArrayMesh
	_save("hat", hat)
	_save("beret", beret)
	_save("scarf", _piece([Cut.Part.SCARF]))
	_save("apron", _piece([Cut.Part.APRON]))
	_save("body", _skin(tailor))
	var fur: ArrayMesh = _fur([_bear.corners(Cut.Part.APRON), vest.get_faces() + hat.get_faces(), smock.get_faces() + beret.get_faces(), _bear.corners(Cut.Part.SCARF)])
	_save("fur", _simpler(fur, NEAR_FUR))
	_save("fur_far", _simpler(fur, FAR_FUR))
	quit()


# The bones and shares of corner `i`.
func _tied(i: int) -> Array:
	var shares: Dictionary[int, float] = _ties.call(&"hangs" if _bear.kind[i] == Cut.Part.APRON else &"pulls", _bear.at[i])
	var arm: float = _bear.on_arm(i) if _bear.kind[i] == Cut.Part.BEAR or _bear.kind[i] == Cut.Part.HARD else 0.0
	for bone: int in shares:
		shares[bone] *= 1.0 - arm
	if arm > 0.0:
		for bone: int in _bear.pull[i]:
			shares[bone] = _bear.pull[i][bone]
	return Ties.call(&"four", shares)


# Bare skin at corner `i` (nose, lips, pads): 0 fur .. 1 bare.
func _bare(i: int) -> float:
	if _bear.kind[i] != Cut.Part.BEAR:
		return 1.0
	var c: Color = _bear.pixel(_bear.uv[i])
	var dark: float = smoothstep(0.5, 0.3, c.v)
	var p: Vector3 = _bear.at[i]
	var hand: float = Vector3(absf(p.x), p.y, p.z).distance_to(BearSkin.HAND + Vector3(0.0, 0.0, 0.04))
	var near: float = maxf(smoothstep(0.2, 0.14, p.distance_to(Ties.get_script_constant_map()["NOSE"] as Vector3)), smoothstep(0.1, 0.07, hand))
	return dark * near


# A piece of the model as it is (the scarf, the apron).
func _piece(kinds: Array[int]) -> ArrayMesh:
	var out: SurfaceTool = SurfaceTool.new()
	out.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in _bear.at.size():
		if _bear.kind[i] in kinds:
			_corner(out, i)
	out.index()
	out.generate_tangents()
	return out.commit()


func _corner(out: SurfaceTool, i: int) -> void:
	var tied: Array = _tied(i)
	out.set_uv(_bear.uv[i])
	out.set_normal(_bear.normal[i])
	out.set_bones(tied[0] as PackedInt32Array)
	out.set_weights(tied[1] as PackedFloat32Array)
	out.add_vertex(_bear.at[i])


# The bear itself: skin, eyes, claws and eyelids.
func _skin(tailor: RefCounted) -> ArrayMesh:
	var out: SurfaceTool = SurfaceTool.new()
	out.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in _bear.at.size():
		if _bear.kind[i] <= Cut.Part.EYES:
			var bare: float = _bare(i)
			var fur: Color = _ties.call(&"tone", _bear.at[i], _bear.normal[i])
			fur.a = 1.0 - bare
			out.set_color(fur)
			out.set_uv2(Vector2(1.0 if _bear.kind[i] == Cut.Part.EYES else 0.6 * bare, 0.0))
			_corner(out, i)
	tailor.call(&"lids", func(p: Vector3, normal: Vector3, bone: int) -> void:
		out.set_color(Color(0.36, 0.31, 0.28, 1.0))
		out.set_uv2(Vector2(0.25, 0.0))
		out.set_uv(Vector2.ZERO)
		out.set_normal(normal)
		out.set_bones(PackedInt32Array([bone, 0, 0, 0]))
		out.set_weights(PackedFloat32Array([1.0, 0.0, 0.0, 0.0]))
		out.add_vertex(p))
	out.index()
	return out.commit()


# One layer of the skin that fur grows on. `covers`: the triangles of the
# apron, the vest, the smock and the scarf, which press it flat.
func _fur(covers: Array[PackedVector3Array]) -> ArrayMesh:
	var out: SurfaceTool = SurfaceTool.new()
	out.begin(Mesh.PRIMITIVE_TRIANGLES)
	out.set_custom_format(0, SurfaceTool.CUSTOM_RGB_FLOAT)
	var over: Array[TriangleMesh] = []
	for faces: PackedVector3Array in covers:
		var solid: TriangleMesh = TriangleMesh.new()
		solid.create_from_faces(faces)
		over.append(solid)
	for t: int in range(0, _bear.at.size(), 3):
		if _bear.kind[t] != Cut.Part.BEAR:
			continue
		var long: Array[float] = []
		for i: int in range(t, t + 3):
			long.append((_ties.call(&"fur", _bear.at[i], _bear.normal[i]) as float) * (1.0 - smoothstep(0.1, 0.5, _bare(i))))
		if long.max() <= 0.02:
			continue
		for k: int in 3:
			var i: int = t + k
			var arm: float = _bear.on_arm(i)
			var color: Color = _ties.call(&"tone", _bear.at[i], _bear.normal[i])
			out.set_custom(0, Color(_bear.at[i].x, _bear.at[i].y, _bear.at[i].z))
			var hidden: Array[float] = []
			for solid: TriangleMesh in over:
				hidden.append(_covered(solid, _bear.at[i], _bear.normal[i], 0.03 if solid == over[3] else 0.1) * (1.0 - arm if solid == over[1] or solid == over[2] else 1.0))
			color.a = long[k] * (1.0 - hidden[3])  # every bear has a scarf
			out.set_color(color)
			out.set_uv(Vector2(hidden[0], hidden[1]))
			out.set_uv2(Vector2(hidden[2], 0.0))
			var comb: Vector3 = _ties.call(&"comb", _bear.at[i], _bear.normal[i], arm)
			out.set_tangent(Plane(comb, 1.0))
			var tied: Array = _tied(i)
			out.set_normal(_bear.normal[i])
			out.set_bones(tied[0] as PackedInt32Array)
			out.set_weights(tied[1] as PackedFloat32Array)
			out.add_vertex(_bear.at[i])
	out.index()
	return out.commit()


# The mesh with about `count` triangles, keeping its shape.
func _simpler(mesh: ArrayMesh, count: int) -> ArrayMesh:
	var from: SurfaceTool = SurfaceTool.new()
	from.create_from(mesh, 0)
	var index: PackedInt32Array = from.generate_lod(0.02, count * 3)
	var a: Array = mesh.surface_get_arrays(0)
	a[Mesh.ARRAY_INDEX] = index
	var out: SurfaceTool = SurfaceTool.new()
	out.create_from_arrays(a)
	out.deindex()
	out.index()
	return out.commit()


# 1 where something lies within `near` (m) over the skin at `p`, else 0.
func _covered(solid: TriangleMesh, p: Vector3, normal: Vector3, near: float) -> float:
	var hit: Dictionary = solid.intersect_ray(p - normal * 0.005, normal)
	return 1.0 if not hit.is_empty() and (hit["position"] as Vector3).distance_to(p) < near else 0.0


func _save(piece: String, mesh: ArrayMesh) -> void:
	var path: String = BearSkin.FOLDER + "bear_%s.res" % piece
	print("%s: %d triangles, %s" % [piece, mesh.surface_get_array_index_len(0) / 3, error_string(ResourceSaver.save(mesh, path, ResourceSaver.FLAG_COMPRESS))])
