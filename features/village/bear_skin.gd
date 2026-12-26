class_name BearSkin
extends Skeleton3D
## Gives the Tripo polar bear legs that move: its model is one solid piece
## without bones, so this ties the lowest part of it to two paw bones and the
## rest to a body bone, fading in between. PolarBear moves the bones.
## Looks only. Must NOT change game state.

const BODY: int = 0
const PAWS: PackedInt32Array = [1, 2]
## Up to this share of the bear's height a point belongs to its paw; above
## the second it belongs to the body.
const PAW_TOP: float = 0.07
const HIP: float = 0.28
## Within this share of the height from the middle, both paws pull (the apron).
const MIDDLE: float = 0.05

static var _meshes: Dictionary[Mesh, ArrayMesh] = {}  # tied meshes, shared by every bear


## The bear `model` (a scene, not in the tree yet; it is used up) with bones.
## In the skeleton's space the bear stands on the ground and faces +z.
static func rig(model: Node3D) -> BearSkin:
	var out: BearSkin = BearSkin.new()
	for bone: String in ["body", "paw_l", "paw_r"]:
		out.add_bone(bone)
	for found: Node in model.find_children("*", "MeshInstance3D", true, false):
		var part: MeshInstance3D = found as MeshInstance3D
		var at: Transform3D = _within(part, model)
		if not _meshes.has(part.mesh):
			_meshes[part.mesh] = _tie(part, at)
		var skin: Skin = Skin.new()
		for bone: int in 3:
			skin.add_bind(bone, at)
		var view: MeshInstance3D = MeshInstance3D.new()
		view.mesh = _meshes[part.mesh]
		view.skin = skin
		out.add_child(view)
		view.skeleton = NodePath("..")
	model.free()
	return out


# Where `part` is in the space above `model` (so with the model's own scale).
static func _within(part: Node3D, model: Node3D) -> Transform3D:
	var at: Transform3D = part.transform
	var node: Node3D = part
	while node != model:
		node = node.get_parent() as Node3D
		at = node.transform * at
	return at


# A copy of the part's mesh with every point tied to the bones.
static func _tie(part: MeshInstance3D, at: Transform3D) -> ArrayMesh:
	var out: ArrayMesh = ArrayMesh.new()
	var box: AABB = at * part.mesh.get_aabb()
	for s: int in part.mesh.get_surface_count():
		var arrays: Array = part.mesh.surface_get_arrays(s)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var bones: PackedInt32Array = PackedInt32Array()
		var weights: PackedFloat32Array = PackedFloat32Array()
		bones.resize(points.size() * 4)
		weights.resize(points.size() * 4)
		for i: int in points.size():
			var p: Vector3 = at * points[i]
			var paw: float = 1.0 - smoothstep(PAW_TOP, HIP, (p.y - box.position.y) / box.size.y)
			var right: float = smoothstep(-MIDDLE, MIDDLE, p.x / box.size.y)
			bones[i * 4 + 1] = PAWS[0]
			bones[i * 4 + 2] = PAWS[1]
			weights[i * 4] = 1.0 - paw
			weights[i * 4 + 1] = paw * (1.0 - right)
			weights[i * 4 + 2] = paw * right
		arrays[Mesh.ARRAY_BONES] = bones
		arrays[Mesh.ARRAY_WEIGHTS] = weights
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		out.surface_set_material(s, part.get_active_material(s))
	return out
