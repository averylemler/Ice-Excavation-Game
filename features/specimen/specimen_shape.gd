class_name SpecimenShape
extends RefCounted
## Turns the specimen's primitive meshes (spheres, capsules, cylinders, boxes)
## into a signed distance function: how far a point is from the specimen.
## Used to hollow its space out of the ice, to damage it, and to place
## exposure sample points. Pure math after setup. Must NOT touch ice or nodes' state.
##
## Placeholder models are built from primitives so this is exact. A real model
## (a .glb) keeps rough primitives as hidden children of a node named
## SHAPE_NODE; only those are read, the visible mesh is never used for gameplay.

enum Kind { SPHERE, CAPSULE, CYLINDER, BOX }

## Name of the hidden node holding a real model's primitive stand-in parts.
const SHAPE_NODE: String = "ShapeParts"

var _kinds: Array[Kind] = []
var _inverse: Array[Transform3D] = []
var _params: Array[Vector3] = []
var _meshes: Array[Mesh] = []
var _transforms: Array[Transform3D] = []


## The meshes that define a find's shape: the children of SHAPE_NODE when the
## scene has one (real model), otherwise every MeshInstance3D (placeholder).
static func shape_meshes(root: Node) -> Array[MeshInstance3D]:
	var holder: Node = root.get_node_or_null(SHAPE_NODE)
	var out: Array[MeshInstance3D] = []
	for node: Node in (holder if holder != null else root).find_children("*", "MeshInstance3D", true, false):
		out.append(node as MeshInstance3D)
	return out


## Reads the shape meshes below `root` (transforms relative to root).
func build_from(root: Node3D) -> void:
	for mi: MeshInstance3D in shape_meshes(root):
		var xf: Transform3D = root.global_transform.affine_inverse() * mi.global_transform \
				if root.is_inside_tree() else _relative_transform(root, mi)
		_add(mi.mesh, xf)


## Signed distance from a point (in the specimen's local space) to its surface.
func distance(p: Vector3) -> float:
	var best: float = INF
	for i: int in _kinds.size():
		best = minf(best, part_distance(p, i))
	return best


## Number of primitive parts.
func part_count() -> int:
	return _kinds.size()


## Centre (specimen-local) and radius of a sphere containing one part.
func part_bounds(i: int) -> Vector4:
	var aabb: AABB = _transforms[i] * _meshes[i].get_aabb()
	var c: Vector3 = aabb.get_center()
	return Vector4(c.x, c.y, c.z, aabb.size.length() * 0.5)


## Signed distance from p (specimen-local) to part i only.
func part_distance(p: Vector3, i: int) -> float:
	var q: Vector3 = _inverse[i] * p
	var prm: Vector3 = _params[i]
	var d: float
	match _kinds[i]:
		Kind.SPHERE:
			d = q.length() - prm.x
		Kind.CAPSULE:
			var half: float = maxf(prm.y * 0.5 - prm.x, 0.0)
			d = Vector3(q.x, q.y - clampf(q.y, -half, half), q.z).length() - prm.x
		Kind.CYLINDER:
			var dx: float = Vector2(q.x, q.z).length() - prm.x
			var dy: float = absf(q.y) - prm.y * 0.5
			d = minf(maxf(dx, dy), 0.0) + Vector2(maxf(dx, 0.0), maxf(dy, 0.0)).length()
		_:
			var b: Vector3 = q.abs() - prm * 0.5
			d = b.max(Vector3.ZERO).length() + minf(maxf(b.x, maxf(b.y, b.z)), 0.0)
	return d


## Outward surface direction at p (gradient of distance()).
func normal_at(p: Vector3) -> Vector3:
	var e: float = 0.002
	return Vector3(
		distance(p + Vector3(e, 0, 0)) - distance(p - Vector3(e, 0, 0)),
		distance(p + Vector3(0, e, 0)) - distance(p - Vector3(0, e, 0)),
		distance(p + Vector3(0, 0, e)) - distance(p - Vector3(0, 0, e))).normalized()


## Box (specimen-local) containing every part.
func bounds() -> AABB:
	var box: AABB = AABB()
	for i: int in _meshes.size():
		var b: AABB = _transforms[i] * _meshes[i].get_aabb()
		box = b if i == 0 else box.merge(b)
	return box


## Radius of a sphere around the local origin that contains the whole shape.
func bounding_radius() -> float:
	var r: float = 0.0
	for i: int in _meshes.size():
		var aabb: AABB = _transforms[i] * _meshes[i].get_aabb()
		for c: int in 8:
			r = maxf(r, aabb.get_endpoint(c).length())
	return r


## Evenly spread points on the OUTER surface (hidden overlaps are skipped).
## Deterministic for a given seed.
func sample_surface(count: int, seed: int, skin: float) -> PackedVector3Array:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed
	var tris: PackedVector3Array = PackedVector3Array()
	var areas: PackedFloat32Array = PackedFloat32Array()
	var sags: PackedFloat32Array = PackedFloat32Array()
	var total: float = 0.0
	for i: int in _meshes.size():
		var faces: PackedVector3Array = _meshes[i].get_faces()
		# A flat facet of a big round part dips inside the true curved surface
		# (about 2 % of the radius at 16 segments), so allow that much extra.
		var sag: float = (_transforms[i] * _meshes[i].get_aabb()).size.length() * 0.02
		for f: int in range(0, faces.size(), 3):
			var a: Vector3 = _transforms[i] * faces[f]
			var b: Vector3 = _transforms[i] * faces[f + 1]
			var c: Vector3 = _transforms[i] * faces[f + 2]
			tris.append_array([a, b, c])
			total += (b - a).cross(c - a).length() * 0.5
			areas.append(total)
			sags.append(sag)
	var out: PackedVector3Array = PackedVector3Array()
	var attempts: int = 0
	while out.size() < count and attempts < count * 20 and total > 0.0:
		attempts += 1
		var t: int = areas.bsearch(rng.randf() * total)
		t = mini(t, areas.size() - 1)
		var u: float = rng.randf()
		var v: float = rng.randf()
		if u + v > 1.0:
			u = 1.0 - u
			v = 1.0 - v
		var p: Vector3 = tris[t * 3] + (tris[t * 3 + 1] - tris[t * 3]) * u + (tris[t * 3 + 2] - tris[t * 3]) * v
		if distance(p) > -(skin + sags[t]):  # on the outside, not buried inside another part
			out.append(p)
	return out


func _add(mesh: Mesh, xf: Transform3D) -> void:
	var kind: Kind
	var prm: Vector3
	if mesh is SphereMesh:
		kind = Kind.SPHERE
		prm = Vector3((mesh as SphereMesh).radius, 0, 0)
	elif mesh is CapsuleMesh:
		kind = Kind.CAPSULE
		prm = Vector3((mesh as CapsuleMesh).radius, (mesh as CapsuleMesh).height, 0)
	elif mesh is CylinderMesh:
		var cyl: CylinderMesh = mesh as CylinderMesh
		kind = Kind.CYLINDER
		prm = Vector3((cyl.top_radius + cyl.bottom_radius) * 0.5, cyl.height, 0)
	elif mesh is BoxMesh:
		kind = Kind.BOX
		prm = (mesh as BoxMesh).size
	else:
		push_warning("SpecimenShape: unsupported mesh %s ignored" % mesh)
		return
	_kinds.append(kind)
	_params.append(prm)
	_inverse.append(xf.affine_inverse())
	_meshes.append(mesh)
	_transforms.append(xf)


static func _relative_transform(root: Node3D, node: Node3D) -> Transform3D:
	var xf: Transform3D = Transform3D.IDENTITY
	var n: Node = node
	while n != null and n != root:
		if n is Node3D:
			xf = (n as Node3D).transform * xf
		n = n.get_parent()
	return xf
