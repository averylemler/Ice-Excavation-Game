class_name BearSkin
extends Skeleton3D
## Gives the Tripo polar bear legs and arms that move. Its model is one solid
## piece, so tools/bear_rig/build_trader_rig.gd cut the arms loose and tied
## the mesh to these bones; this puts it together and poses it. PolarBear says
## how. Looks only. Must NOT change game state.

const MESH: String = "res://assets/village/polar_bear_trader/polar_bear_trader_rig.res"
const COLORS: String = "res://assets/village/polar_bear_trader/polar_bear_trader_rig_color.jpg"
## The bear's model_scale the mesh was built at.
const BUILT_SCALE: float = 0.85
## Bones. Pairs are left and right: x below 0, then above.
const BODY: int = 0
const PAWS: PackedInt32Array = [1, 2]
const UPPER: PackedInt32Array = [3, 4]
const LOWER: PackedInt32Array = [5, 6]
## The upper arm near the elbow: it turns about itself with the forearm, so the
## elbow only bends.
const TWIST: PackedInt32Array = [7, 8]
## How much of that turn (0..1) the shoulder takes; the rest is spread along the arm.
const SHOULDER_TURN: float = 0.33
## Joints of the arm at x above 0 (m, at BUILT_SCALE).
const SHOULDER: Vector3 = Vector3(0.38, 1.2, 0.04)
const ELBOW: Vector3 = Vector3(0.46, 0.92, 0.06)
const HAND: Vector3 = Vector3(0.26, 0.82, 0.42)


## The bear at `size` (its model_scale), wearing the materials of `model` (the
## Tripo scene; it is used up). It stands on the ground and faces +z.
static func rig(model: Node3D, size: float) -> BearSkin:
	var out: BearSkin = BearSkin.new()
	var grow: float = size / BUILT_SCALE
	var skin: Skin = Skin.new()
	var parents: PackedInt32Array = [-1, -1, -1, BODY, BODY, UPPER[0], UPPER[1], BODY, BODY]
	for bone: int in parents.size():
		out.add_bone(["body", "paw_l", "paw_r", "upper_l", "upper_r", "lower_l", "lower_r", "twist_l", "twist_r"][bone] as String)
		out.set_bone_parent(bone, parents[bone])
		var at: Vector3 = Vector3.ZERO
		if bone >= UPPER[0]:
			at = joint(ELBOW if bone in LOWER else SHOULDER, (bone + 1) % 2)
		var up: Vector3 = joint(SHOULDER, (bone + 1) % 2) if bone in LOWER else Vector3.ZERO
		out.set_bone_rest(bone, Transform3D(Basis.IDENTITY, (at - up) * grow))
		out.set_bone_pose(bone, out.get_bone_rest(bone))
		skin.add_bind(bone, Transform3D(Basis.from_scale(Vector3.ONE * grow), -at * grow))
	var view: MeshInstance3D = MeshInstance3D.new()
	view.mesh = load(MESH) as ArrayMesh
	view.skin = skin
	var part: MeshInstance3D = model.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	var looks: StandardMaterial3D = part.get_active_material(0).duplicate() as StandardMaterial3D
	looks.albedo_texture = load(COLORS) as Texture2D  # the fur behind the arms painted
	view.material_override = looks
	out.add_child(view)
	view.skeleton = NodePath("..")
	model.free()
	return out


## Joint `at` of arm `side` (0: x below 0).
static func joint(at: Vector3, side: int) -> Vector3:
	return at if side == 1 else at * Vector3(-1.0, 1.0, 1.0)


## Where `part` is in the space above `model` (so with the model's own scale).
static func within(part: Node3D, model: Node3D) -> Transform3D:
	var at: Transform3D = part.transform
	var node: Node3D = part
	while node != model:
		node = node.get_parent() as Node3D
		at = node.transform * at
	return at


## Which way the upper arm and the forearm of the arm at x above 0 point when
## the bear just stands, as [Vector3, Vector3].
static func resting() -> Array[Vector3]:
	return [(ELBOW - SHOULDER).normalized(), (HAND - ELBOW).normalized()]


## Points arm `side` (0: x below 0): the upper arm along `upper`, the forearm
## along `lower` (body space, given for the arm at x above 0).
func aim_arm(side: int, upper: Vector3, lower: Vector3) -> void:
	var rest: Array[Vector3] = resting()
	var swing: Quaternion = Quaternion(joint(rest[0], side), joint(upper.normalized(), side))
	var hinge: Vector3 = joint(rest[0], side).cross(joint(rest[1], side)).normalized()
	var turned: Vector3 = joint(upper, side).cross(joint(lower, side)).normalized()
	var twist: Quaternion = _turn(joint(rest[0], side), hinge, joint(upper.normalized(), side), turned)
	var turn_upper: Quaternion = swing.slerp(twist, SHOULDER_TURN)
	set_bone_pose_rotation(UPPER[side], turn_upper)
	set_bone_pose_rotation(TWIST[side], twist)
	set_bone_pose_rotation(LOWER[side], turn_upper.inverse() * _turn(joint(rest[1], side), hinge, joint(lower.normalized(), side), turned))


# The turn that takes direction `a` with elbow axis `hinge` to `b` with `turned`.
func _turn(a: Vector3, hinge: Vector3, b: Vector3, turned: Vector3) -> Quaternion:
	return (Basis(b, turned, b.cross(turned)) * Basis(a, hinge, a.cross(hinge)).transposed()).get_rotation_quaternion()
