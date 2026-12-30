class_name PolarBear
extends Node3D
## A polar bear (placeholder model built from shapes). Stands upright, faces
## +z. Knows a few poses (stand, walk, wave with its arms up, work, climb a
## ladder) and can carry an ice block. Its feet follow the ground it covers
## (BearGait), so they never slide, and it turns smoothly. Cosmetic only:
## VillageView and WorkerView move it.
## With `model` set (a Tripo model scene) it shows that instead of the
## shapes; with `walks` too it gets legs that move (BearSkin).
## BearSounds (features/audio) finds every bear through GROUP and gives it steps,
## work noises and a voice from its pose.
## Must NOT change game state.

enum Pose { STAND, WALK, HANG, BUILD, CLIMB }

## Every polar bear in the level is in this group.
const GROUP: StringName = &"polar_bears"

const FUR: Color = Color(0.95, 0.94, 0.9)
const SHADE: Color = Color(0.85, 0.84, 0.8)
const DARK: Color = Color(0.06, 0.06, 0.07)
const SCARF: Color = Color(0.78, 0.16, 0.14)
## Heights (m) of the hips and ankles of the bear built from shapes.
const HIP: float = 0.42
const ANKLE: float = 0.06
## How fast it turns (radians per second) and changes pose (higher is faster).
const TURN_SPEED: float = 9.0
const POSE_SPEED: float = 12.0
## Metres climbed per pair of steps (two rungs).
const CLIMB_STRIDE: float = 0.6
## Where the carried block is: in its arms, or on its back while it climbs.
const IN_ARMS: Vector3 = Vector3(0.0, 0.85, 0.48)
const ON_BACK: Vector3 = Vector3(0.0, 0.95, -0.42)

var pose: Pose = Pose.STAND
## Set before adding to the tree: a model scene to show instead of shapes,
## its size, and whether this bear ever walks.
var model: PackedScene = null
var model_scale: float = 1.0
var walks: bool = false

var _time: float = 0.0
var _body: Node3D = Node3D.new()
var _arm_l: Node3D = Node3D.new()
var _arm_r: Node3D = Node3D.new()
var _legs: Array[Node3D] = [Node3D.new(), Node3D.new()]
var _paws: Array[Node3D] = [Node3D.new(), Node3D.new()]
var _skin: BearSkin = null
var _gait: BearGait = BearGait.new(0.17, 0.5, 0.12)
var _block: MeshInstance3D = null
var _block_mat: StandardMaterial3D = ShapeKit.mat(Color.WHITE, 0.3)
var _yaw: float = 0.0  # turning toward this
var _turning: bool = false
var _last: Vector3 = Vector3.INF
var _arms: float = 0.0  # how far the arms are up (radians)
var _amount: Dictionary[Pose, float] = {Pose.WALK: 0.0, Pose.HANG: 0.0, Pose.BUILD: 0.0, Pose.CLIMB: 0.0}  # 0..1, fades between poses
var _climbed: float = 0.0  # share of a pair of climbing steps


func _ready() -> void:
	add_to_group(GROUP)
	_build()
	for i: int in 2:
		_move_leg(i)


func _process(delta: float) -> void:
	_time += delta
	if _turning:
		rotation.y = rotate_toward(rotation.y, _yaw, TURN_SPEED * delta)
		_turning = absf(angle_difference(rotation.y, _yaw)) > 0.001
	if _last.is_finite():
		_climbed = fposmod(_climbed + (global_position.y - _last.y) / CLIMB_STRIDE, 1.0)
	_last = global_position
	var fade: float = 1.0 - exp(-POSE_SPEED * delta)
	for p: Pose in _amount:
		_amount[p] = lerpf(_amount[p], 1.0 if pose == p else 0.0, fade)
	_gait.step(global_transform, delta)
	_move_body()
	_move_arms(fade)
	for i: int in 2:
		_move_leg(i)


## Shows an ice block of `color` in its arms, or hides it (`visible` false).
func carry(color: Color, visible_block: bool = true) -> void:
	_block_mat.albedo_color = color
	_block.visible = visible_block


## Turns to look along `direction` (world, xz): smoothly, or at once if the
## bear was just put here or `at_once` is set.
func face(direction: Vector3, at_once: bool = false) -> void:
	if Vector2(direction.x, direction.z).length() <= 0.001:
		return
	_yaw = atan2(direction.x, direction.z)
	_turning = true
	if at_once or not _last.is_finite() or global_position.distance_to(_last) > BearGait.TELEPORT:
		rotation.y = _yaw
		_turning = false


## The part that moves as it breathes and walks: clothes go on this.
func body() -> Node3D:
	return _body


## Its right arm: tools it holds go on this (the hand is 0.47 m down).
func arm() -> Node3D:
	return _arm_r


## Paws it has put down while walking so far (BearSounds).
func steps_taken() -> int:
	return _gait.steps


## Seconds one stride takes at `speed` m/s (the model lab films one).
func walk_cycle(speed: float) -> float:
	return _gait.cycle(speed)


func _move_body() -> void:
	var work: float = _amount[Pose.BUILD]
	_body.position.y = _gait.bounce * 0.025 + absf(sin(_time * 4.5)) * 0.04 * work
	_body.rotation.z = _gait.lean * 0.05
	_body.scale.y = 1.0 + sin(_time * 1.6) * 0.006  # breathing: the feet stay on the ground
	if model != null:  # leans into its work
		_body.rotation.x = (0.08 + sin(_time * 9.0) * 0.04) * work


func _move_arms(fade: float) -> void:
	if _skin != null:
		_move_skin_arms()
	var up: float = 0.9 if _block.visible else 0.0
	match pose:
		Pose.HANG:
			up = PI
		Pose.BUILD:
			up = 1.2
		Pose.CLIMB:
			up = 1.7
	_arms = lerpf(_arms, up, fade)
	_block.position = (IN_ARMS if model == null else IN_ARMS - Vector3(0.0, 0.0, 0.06)).lerp(ON_BACK, _amount[Pose.CLIMB])
	var hammer: float = sin(_time * 9.0) * 0.5 * _amount[Pose.BUILD]
	var reach: float = _climb_wave(0.5) * 0.45 * _amount[Pose.CLIMB]
	var free: float = clampf(1.0 - _arms / 0.9, 0.0, 1.0)  # arms swing against the legs
	_arm_l.rotation.x = -_arms - hammer - reach + _gait.feet[0].z * 1.8 * free
	_arm_r.rotation.x = -_arms - hammer + reach + _gait.feet[1].z * 1.8 * free
	var wave: float = (0.35 + sin(_time * 9.0) * 0.3) * _amount[Pose.HANG]
	_arm_l.rotation.z = -wave
	_arm_r.rotation.z = wave


# The trader's arms: the way each half of the arm points in every pose,
# mixed by how far the bear is into it. Given for the arm at x above 0.
func _move_skin_arms() -> void:
	var rest: Array[Vector3] = BearSkin.resting()
	var hammer: float = sin(_time * 9.0)
	for i: int in 2:
		var swing: Basis = Basis(Vector3.RIGHT, 0.0 if _block.visible else _gait.feet[i].z * 1.8)
		var upper: Vector3 = swing * rest[0]
		var lower: Vector3 = swing * rest[1]
		var climb: float = _climb_wave(0.5 * (1 - i))
		var turns: float = 0.4 * hammer
		var poses: Dictionary[Pose, Array] = {
			Pose.HANG: [Vector3(0.9, 0.45, 0.15), Vector3(0.25 + turns, 1.0, 0.2)],
			Pose.BUILD: [Vector3(0.3, -0.55 + 0.25 * hammer, 0.7), Vector3(-0.2, 0.35 + 0.75 * hammer, 0.8)],
			Pose.CLIMB: [Vector3(0.45, 0.15 + 0.45 * climb, 0.75), Vector3(-0.15, 0.85 + 0.15 * climb, 0.45)]}
		for p: Pose in poses:
			upper = upper.lerp((poses[p][0] as Vector3).normalized(), _amount[p])
			lower = lower.lerp((poses[p][1] as Vector3).normalized(), _amount[p])
		_skin.aim_arm(i, upper, lower)


# Paw `i` (0: x below 0) where the gait or the ladder has it, and its leg.
func _move_leg(i: int) -> void:
	var climb: float = _amount[Pose.CLIMB]
	var foot: Vector3 = _gait.feet[i]
	foot = foot.lerp(Vector3(foot.x, (_climb_wave(0.5 * i) + 1.0) * CLIMB_STRIDE * 0.25, 0.28), climb)
	var tip: Basis = Basis(Vector3.RIGHT, _gait.tips[i])
	var ankle: Vector3 = foot + Vector3(0.0, ANKLE, 0.0)
	if _skin != null:
		var home: Vector3 = Vector3(foot.x, ANKLE, 0.0) if climb > 0.0 else Vector3(_gait.home(i).x, ANKLE, 0.0)
		_skin.set_bone_pose(BearSkin.PAWS[i], Transform3D(tip, ankle - tip * home))
		_skin.set_bone_pose(BearSkin.BODY, _body.transform)
		return
	if model != null:
		return
	_paws[i].transform = Transform3D(tip, ankle)
	var hip: Vector3 = _body.transform * Vector3(-0.17 if i == 0 else 0.17, HIP, 0.0)
	var down: Vector3 = ankle - hip
	_legs[i].position = hip
	_legs[i].basis = Basis(Quaternion(Vector3.DOWN, down.normalized())) \
			* Basis.from_scale(Vector3(1.0, down.length() / (HIP - ANKLE), 1.0))


# 1 to -1 and back over a pair of climbing steps: straight down while the paw
# holds a rung (as fast as the bear climbs), quickly up to the next one.
func _climb_wave(offset: float) -> float:
	var at: float = fposmod(_climbed + offset, 1.0)
	return 1.0 - at * 4.0 if at < 0.5 else -cos((at - 0.5) * TAU)


func _build() -> void:
	var fur: StandardMaterial3D = ShapeKit.mat(FUR, 0.95)
	var shade: StandardMaterial3D = ShapeKit.mat(SHADE, 0.95)
	var dark: StandardMaterial3D = ShapeKit.mat(DARK, 0.4)
	add_child(_body)
	_block = ShapeKit.box(_body, Vector3(0.45, 0.3, 0.3), _block_mat, IN_ARMS)
	_block.visible = false
	if model != null:
		var m: Node3D = model.instantiate() as Node3D
		if walks:
			_gait = BearGait.new(0.26, 0.42, 0.11)
			_skin = BearSkin.rig(m, model_scale)
			add_child(_skin)
		else:
			m.scale = Vector3.ONE * model_scale
			_body.add_child(m)
		return
	for i: int in 2:
		add_child(_legs[i])
		add_child(_paws[i])
		ShapeKit.capsule(_legs[i], 0.14, 0.46, fur, Vector3(0.0, -0.16, 0.0))
		ShapeKit.sphere(_paws[i], Vector3(0.24, 0.12, 0.3), shade, Vector3(0.0, 0.0, 0.05))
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
