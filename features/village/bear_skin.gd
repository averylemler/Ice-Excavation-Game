class_name BearSkin
extends Skeleton3D
## The bones and the skin of a bear: one body (cut out of the Tripo trader by
## tools/bear_rig/), its layers of fur (BearFur) and the clothes it wears.
## PolarBear says how it stands and moves; this puts the bones there.
## Looks only. Must NOT change game state.

## What a bear can wear. TOWN wears just a scarf.
enum Wear { TOWN, TRADER, CREW, ARTIST }

const FOLDER: String = "res://assets/village/bear/"
const LOOK: BearLook = preload("res://data/village/bear_look.tres")
const SKIN_SHADER: Shader = preload("res://features/village/bear_skin.gdshader")
const CLOTH_SHADER: Shader = preload("res://features/village/bear_cloth.gdshader")
const COLORS: Texture2D = preload("res://assets/village/polar_bear_trader/polar_bear_trader_rig_color.jpg")
## The bear's model_scale the meshes were built at.
const BUILT_SCALE: float = 0.85
## Bones. Pairs are left and right: x below 0, then above.
const BODY: int = 0
const PAWS: PackedInt32Array = [1, 2]
const UPPER: PackedInt32Array = [3, 4]
const LOWER: PackedInt32Array = [5, 6]
## The upper arm near the elbow: it turns about itself with the forearm, so the
## elbow only bends.
const TWIST: PackedInt32Array = [7, 8]
const CHEST: int = 9
const HEAD: int = 10
const THIGHS: PackedInt32Array = [11, 12]
const SHINS: PackedInt32Array = [13, 14]
const EARS: PackedInt32Array = [15, 16]
const LIDS: PackedInt32Array = [17, 18]
## Where an apron or a smock hangs over each leg: pushed along by the knee, but upright.
const HEMS: PackedInt32Array = [19, 20]
## How much of that turn (0..1) the shoulder takes; the rest is spread along the arm.
const SHOULDER_TURN: float = 0.33
## Joints of the limbs at x above 0 (m, at BUILT_SCALE).
const SHOULDER: Vector3 = Vector3(0.38, 1.2, 0.04)
const ELBOW: Vector3 = Vector3(0.46, 0.92, 0.06)
const HAND: Vector3 = Vector3(0.26, 0.82, 0.42)
const HIP: Vector3 = Vector3(0.24, 0.5, -0.02)
const KNEE: Vector3 = Vector3(0.27, 0.28, 0.06)
const ANKLE: Vector3 = Vector3(0.27, 0.06, 0.0)
const WAIST: Vector3 = Vector3(0.0, 0.72, -0.02)
const NECK: Vector3 = Vector3(0.0, 1.4, 0.02)
const EAR: Vector3 = Vector3(0.19, 1.75, 0.18)
const EYE: Vector3 = Vector3(0.0843, 1.7325, 0.367)
## Every bone: name, the bone it hangs on, its joint. In the order above.
const BONES: Array[Array] = [["body", -1, Vector3.ZERO], ["paw_l", -1, ANKLE], ["paw_r", -1, ANKLE],
	["upper_l", CHEST, SHOULDER], ["upper_r", CHEST, SHOULDER], ["lower_l", 3, ELBOW], ["lower_r", 4, ELBOW],
	["twist_l", CHEST, SHOULDER], ["twist_r", CHEST, SHOULDER], ["chest", BODY, WAIST], ["head", CHEST, NECK],
	["thigh_l", -1, HIP], ["thigh_r", -1, HIP], ["shin_l", -1, KNEE], ["shin_r", -1, KNEE],
	["ear_l", HEAD, EAR], ["ear_r", HEAD, EAR], ["lid_l", HEAD, EYE], ["lid_r", HEAD, EYE],
	["hem_l", -1, KNEE], ["hem_r", -1, KNEE]]
## The clothes of each Wear: mesh files.
const CLOTHES: Dictionary[Wear, Array] = {Wear.TOWN: ["scarf"], Wear.TRADER: ["scarf", "apron"],
	Wear.CREW: ["scarf", "vest", "hat"], Wear.ARTIST: ["scarf", "smock", "beret"]}

static var _leather: StandardMaterial3D = null

var _grow: float = 1.0
var _skin: Skin = Skin.new()
var _fur: BearFur = null
var _body: MeshInstance3D = null
var _parts: Array[Node3D] = []


## A bear of `size` (model_scale). It stands on the ground and faces +z.
## `tone` tints its fur (white: as it is). It wears nothing yet: call wear().
static func make(size: float, tone: Color = Color.WHITE) -> BearSkin:
	var out: BearSkin = BearSkin.new()
	out._grow = size / BUILT_SCALE
	for bone: int in BONES.size():
		out.add_bone(BONES[bone][0] as String)
	for bone: int in BONES.size():
		var parent: int = BONES[bone][1]
		out.set_bone_parent(bone, parent)
		var up: Vector3 = _joint_of(parent) if parent >= 0 else Vector3.ZERO
		out.set_bone_rest(bone, Transform3D(Basis.IDENTITY, (_joint_of(bone) - up) * out._grow))
		out.set_bone_pose(bone, out.get_bone_rest(bone))
		out._skin.add_bind(bone, Transform3D(Basis.from_scale(Vector3.ONE * out._grow), -_joint_of(bone) * out._grow))
	var skin: ShaderMaterial = ShaderMaterial.new()
	skin.shader = SKIN_SHADER
	skin.set_shader_parameter(&"colors", COLORS)
	skin.set_shader_parameter(&"tone", tone)
	out._body = out._show("body", skin)
	out._fur = BearFur.new(out._grow, tone)
	out.add_child(out._fur)
	out._fur.build(out._skin)
	return out


## Joint `at` of limb `side` (0: x below 0).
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


## Which way the upper arm and the forearm of the arm at x above 0 point in
## the model, as [Vector3, Vector3].
static func resting() -> Array[Vector3]:
	return [(ELBOW - SHOULDER).normalized(), (HAND - ELBOW).normalized()]


## Dresses the bear: `color` is the colour of a crew's hat and vest, `scarf`
## of its scarf.
func wear(clothes: Wear, color: Color, scarf: Color) -> void:
	for part: Node3D in _parts:
		remove_child(part)
		part.queue_free()
	_parts.clear()
	for piece: String in CLOTHES[clothes]:
		if piece == "apron":
			_parts.append(_show(piece, _leather_look()))
		else:
			_parts.append(_show(piece, _cloth(piece, color, scarf)))
	if clothes == Wear.ARTIST:
		_parts.append(_chisel())
	_fur.cover(clothes)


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


## Puts leg `side` between the hip, which moves with `body` (the pose of the
## BODY bone), and `paw` (where the PAWS bone goes): the knee bends forward.
func aim_leg(side: int, body: Transform3D, paw: Transform3D) -> void:
	set_bone_pose(PAWS[side], paw)
	var home: Array[Vector3] = [joint(HIP, side) * _grow, joint(KNEE, side) * _grow, joint(ANKLE, side) * _grow]
	var thigh: float = home[0].distance_to(home[1])
	var shin: float = home[1].distance_to(home[2])
	var hip: Vector3 = body * home[0]
	var down: Vector3 = paw.origin - hip
	var far: float = clampf(down.length(), 0.01, (thigh + shin) * 0.999)
	var along: float = (thigh * thigh - shin * shin + far * far) / (2.0 * far)
	var ahead: Vector3 = Vector3.BACK.slide(down.normalized()).normalized()
	var knee: Vector3 = hip + down.normalized() * along + ahead * sqrt(maxf(thigh * thigh - along * along, 0.0))
	set_bone_pose(THIGHS[side], Transform3D(Basis(Quaternion((home[1] - home[0]).normalized(), (knee - hip).normalized())), hip))
	set_bone_pose(SHINS[side], Transform3D(Basis(Quaternion((home[2] - home[1]).normalized(), (paw.origin - knee).normalized())), knee))
	set_bone_pose(HEMS[side], Transform3D(body.basis, knee))


## Where the paw at x above 0 is now, in the model.
func paw() -> Vector3:
	return get_bone_global_pose(LOWER[1]) * ((HAND - ELBOW) * _grow)


## The bear as it stands now as one mesh without bones or fur, for a crowd
## (VillageFittings).
func still() -> ArrayMesh:
	var moved: Array[Transform3D] = []
	for bone: int in BONES.size():
		moved.append(get_bone_global_pose(bone) * _skin.get_bind_pose(bone))
	var out: ImporterMesh = ImporterMesh.new()  # makes lighter versions for further away
	for part: Node in find_children("*", "MeshInstance3D", false, false):
		var view: MeshInstance3D = part as MeshInstance3D
		var from: Array = view.mesh.surface_get_arrays(0)
		var points: PackedVector3Array = from[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = from[Mesh.ARRAY_NORMAL]
		var bones: PackedInt32Array = from[Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array = from[Mesh.ARRAY_WEIGHTS]
		var each: int = bones.size() / points.size()
		for p: int in points.size():
			var at: Vector3 = Vector3.ZERO
			var up: Vector3 = Vector3.ZERO
			for k: int in range(p * each, (p + 1) * each):
				if weights[k] > 0.0:
					at += moved[bones[k]] * points[p] * weights[k]
					up += moved[bones[k]].basis * normals[p] * weights[k]
			points[p] = at
			normals[p] = up.normalized()
		var to: Array = []
		to.resize(Mesh.ARRAY_MAX)
		to[Mesh.ARRAY_VERTEX] = points
		to[Mesh.ARRAY_NORMAL] = normals
		for kind: int in [Mesh.ARRAY_COLOR, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_TEX_UV2, Mesh.ARRAY_INDEX]:
			to[kind] = from[kind]
		out.add_surface(Mesh.PRIMITIVE_TRIANGLES, to, [], {}, view.material_override)
	out.generate_lods(60.0, 0.0, [])
	return out.get_mesh()


## Turns one of the bones that only turn (CHEST, HEAD, EARS, LIDS).
func turn(bone: int, by: Basis) -> void:
	set_bone_pose_rotation(bone, by.get_rotation_quaternion())


## Makes the chest bigger or smaller (breathing, 1 = as built).
func breathe(size: float) -> void:
	set_bone_pose_scale(CHEST, Vector3(size, lerpf(1.0, size, 0.3), size))
	set_bone_pose_scale(HEAD, Vector3(1.0 / size, 1.0 / lerpf(1.0, size, 0.3), 1.0 / size))


# Joint of a bone, on its own side.
static func _joint_of(bone: int) -> Vector3:
	var name: String = BONES[bone][0]
	return joint(BONES[bone][2] as Vector3, 0 if name.ends_with("_l") else 1)


# Adds one of the bear's meshes, tied to the bones.
func _show(file: String, looks: Material) -> MeshInstance3D:
	var view: MeshInstance3D = MeshInstance3D.new()
	view.name = file.capitalize()
	view.mesh = load(FOLDER + "bear_%s.res" % file) as ArrayMesh
	view.skin = _skin
	view.material_override = looks
	add_child(view)
	view.skeleton = NodePath("..")
	return view


func _cloth(piece: String, color: Color, scarf: Color) -> ShaderMaterial:
	var out: ShaderMaterial = ShaderMaterial.new()
	out.shader = CLOTH_SHADER
	out.set_shader_parameter(&"kind", ["scarf", "vest", "hat", "smock", "beret"].find(piece))
	out.set_shader_parameter(&"colors", COLORS)
	out.set_shader_parameter(&"dye", scarf if piece == "scarf" else color if piece in ["vest", "hat"] else LOOK.smock_color if piece == "smock" else LOOK.beret_color)
	return out


# The trader's own leather apron, as Tripo made it.
static func _leather_look() -> StandardMaterial3D:
	if _leather == null:
		var model: Node3D = (load("res://levels/props/polar_bear_model.tscn") as PackedScene).instantiate() as Node3D
		var part: MeshInstance3D = model.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
		_leather = part.get_active_material(0).duplicate() as StandardMaterial3D
		model.free()
	return _leather


# The artist's chisel, in the paw at x above 0.
func _chisel() -> BoneAttachment3D:
	var hold: BoneAttachment3D = BoneAttachment3D.new()
	hold.bone_name = BONES[LOWER[1]][0]
	add_child(hold)
	var tool: Node3D = Node3D.new()
	hold.add_child(tool)
	tool.position = (HAND - ELBOW + Vector3(-0.02, -0.01, 0.05)) * _grow
	tool.rotation = Vector3(0.5, -0.3, 0.9)
	ShapeKit.capsule(tool, 0.022, 0.17, ShapeKit.mat(Color(0.45, 0.26, 0.13), 0.6), Vector3.ZERO)
	var steel: StandardMaterial3D = ShapeKit.mat(Color(0.75, 0.78, 0.82), 0.28)
	steel.metallic = 0.9
	ShapeKit.cylinder(tool, 0.011, 0.016, 0.14, steel, Vector3(0.0, 0.15, 0.0))
	ShapeKit.box(tool, Vector3(0.045, 0.06, 0.008), steel, Vector3(0.0, 0.235, 0.0))
	return hold


# The turn that takes direction `a` with elbow axis `hinge` to `b` with `turned`.
func _turn(a: Vector3, hinge: Vector3, b: Vector3, turned: Vector3) -> Quaternion:
	return (Basis(b, turned, b.cross(turned)) * Basis(a, hinge, a.cross(hinge)).transposed()).get_rotation_quaternion()
