class_name PolarBear
extends Node3D
## The polar bear shopkeeper (placeholder model built from shapes). Stands
## upright, faces +z. Knows a few poses (stand, walk, hang from the zipline,
## build) and can carry an ice block. Cosmetic only: VillageView moves it.
## With `model` set (a Tripo model scene) it shows that instead of the
## shapes, and walks by bobbing and swaying, since the model has no rig.
## BearSounds (features/audio) finds every bear through GROUP and gives it steps,
## work noises and a voice from its pose.
## Must NOT change game state.

enum Pose { STAND, WALK, HANG, BUILD }

## Every polar bear in the level is in this group.
const GROUP: StringName = &"polar_bears"

const FUR: Color = Color(0.95, 0.94, 0.9)
const SHADE: Color = Color(0.85, 0.84, 0.8)
const DARK: Color = Color(0.06, 0.06, 0.07)
const SCARF: Color = Color(0.78, 0.16, 0.14)

var pose: Pose = Pose.STAND
## Set before adding to the tree: a model scene to show instead of shapes.
var model: PackedScene = null
var model_scale: float = 1.0

var _time: float = 0.0
var _body: Node3D = Node3D.new()
var _arm_l: Node3D = Node3D.new()
var _arm_r: Node3D = Node3D.new()
var _leg_l: Node3D = Node3D.new()
var _leg_r: Node3D = Node3D.new()
var _block: MeshInstance3D = null
var _block_mat: StandardMaterial3D = ShapeKit.mat(Color.WHITE, 0.3)


func _ready() -> void:
	add_to_group(GROUP)
	_build()


func _process(delta: float) -> void:
	_time += delta
	var swing: float = 0.0
	var bob: float = 0.0
	var arms_up: float = 0.0
	match pose:
		Pose.WALK:
			swing = sin(_time * 7.0) * 0.6
			bob = absf(sin(_time * 7.0)) * 0.05
		Pose.HANG:
			arms_up = PI
			swing = sin(_time * 3.0) * 0.25
		Pose.BUILD:
			arms_up = 1.2 + sin(_time * 9.0) * 0.5
			bob = absf(sin(_time * 4.5)) * 0.04
		_:
			bob = sin(_time * 1.6) * 0.012  # breathing
	_body.position.y = bob
	if model != null:  # no limbs to swing: sway the whole body instead
		_body.rotation.z = swing * 0.12
		_body.rotation.x = -0.15 if pose == Pose.BUILD else 0.0
		return
	_leg_l.rotation.x = swing
	_leg_r.rotation.x = -swing
	var carry: float = 0.9 if _block.visible and pose != Pose.HANG else 0.0
	_arm_l.rotation.x = -maxf(arms_up, carry) - (swing if arms_up == 0.0 and carry == 0.0 else 0.0)
	_arm_r.rotation.x = -maxf(arms_up, carry) + (swing if arms_up == 0.0 and carry == 0.0 else 0.0)


## Shows an ice block of `color` in its arms, or hides it (`visible` false).
func carry(color: Color, visible_block: bool = true) -> void:
	_block_mat.albedo_color = color
	_block.visible = visible_block


## Turns to look along `direction` (world, xz).
func face(direction: Vector3) -> void:
	if Vector2(direction.x, direction.z).length() > 0.001:
		rotation.y = atan2(direction.x, direction.z)


func _build() -> void:
	var fur: StandardMaterial3D = ShapeKit.mat(FUR, 0.95)
	var shade: StandardMaterial3D = ShapeKit.mat(SHADE, 0.95)
	var dark: StandardMaterial3D = ShapeKit.mat(DARK, 0.4)
	add_child(_body)
	if model != null:
		var m: Node3D = model.instantiate() as Node3D
		m.scale = Vector3.ONE * model_scale
		_body.add_child(m)
		_block = ShapeKit.box(_body, Vector3(0.45, 0.3, 0.3), _block_mat, Vector3(0.0, 0.85, 0.42))
		_block.visible = false
		return
	for leg: Node3D in [_leg_l, _leg_r]:
		var x: float = -0.17 if leg == _leg_l else 0.17
		leg.position = Vector3(x, 0.42, 0.0)
		_body.add_child(leg)
		ShapeKit.capsule(leg, 0.14, 0.5, fur, Vector3(0.0, -0.2, 0.0))
		ShapeKit.sphere(leg, Vector3(0.24, 0.12, 0.3), shade, Vector3(0.0, -0.4, 0.05))
	ShapeKit.sphere(_body, Vector3(0.72, 0.85, 0.6), fur, Vector3(0.0, 0.8, 0.0))
	ShapeKit.sphere(_body, Vector3(0.5, 0.6, 0.2), shade, Vector3(0.0, 0.75, 0.22))  # belly
	ShapeKit.cylinder(_body, 0.27, 0.31, 0.12, ShapeKit.mat(SCARF, 0.9), Vector3(0.0, 1.17, 0.0))
	ShapeKit.box(_body, Vector3(0.14, 0.3, 0.05), ShapeKit.mat(SCARF, 0.9), Vector3(0.14, 1.0, 0.27))
	var head: Node3D = Node3D.new()
	head.position = Vector3(0.0, 1.42, 0.03)
	_body.add_child(head)
	ShapeKit.sphere(head, Vector3(0.48, 0.44, 0.48), fur, Vector3.ZERO)
	ShapeKit.sphere(head, Vector3(0.24, 0.18, 0.26), shade, Vector3(0.0, -0.06, 0.22))  # snout
	ShapeKit.sphere(head, Vector3(0.09, 0.06, 0.06), dark, Vector3(0.0, -0.02, 0.35))  # nose
	for x: float in [-0.12, 0.12]:
		ShapeKit.sphere(head, Vector3(0.06, 0.07, 0.04), dark, Vector3(x, 0.07, 0.21))  # eyes
		ShapeKit.sphere(head, Vector3(0.13, 0.13, 0.07), fur, Vector3(x * 1.45, 0.2, -0.02))  # ears
	for arm: Node3D in [_arm_l, _arm_r]:
		var x: float = -0.38 if arm == _arm_l else 0.38
		arm.position = Vector3(x, 1.05, 0.02)
		_body.add_child(arm)
		ShapeKit.capsule(arm, 0.11, 0.55, fur, Vector3(0.0, -0.22, 0.0))
		ShapeKit.sphere(arm, Vector3(0.18, 0.14, 0.18), shade, Vector3(0.0, -0.47, 0.02))
	_block = ShapeKit.box(_body, Vector3(0.45, 0.3, 0.3), _block_mat, Vector3(0.0, 0.85, 0.48))
	_block.visible = false
