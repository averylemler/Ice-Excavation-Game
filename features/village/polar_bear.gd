class_name PolarBear
extends Node3D
## A polar bear. Stands upright, faces +z. Knows a few poses (stand, walk,
## wave with its arms up, work, climb a ladder) and can carry an ice block.
## Its feet follow the ground it covers (BearGait), so they never slide, it
## turns smoothly, and it breathes, blinks and looks around (BearLife). The
## body, fur and clothes are BearSkin's. Cosmetic only: VillageView,
## VillageBuilding and WorkerView move it. BearSounds (features/audio) finds
## every bear through GROUP and gives it steps, work noises and a voice from
## its pose. Must NOT change game state.

enum Pose { STAND, WALK, HANG, BUILD, CLIMB }

## Every polar bear in the level is in this group.
const GROUP: StringName = &"polar_bears"

## Where the carried block is on a bear as big as the mesh: in its arms, or on
## its back while it climbs.
const IN_ARMS: Vector3 = Vector3(0.0, 0.88, 0.5)
const ON_BACK: Vector3 = Vector3(0.0, 1.0, -0.52)
## How an eyelid is turned when it is open, and closed (radians).
const LID_OPEN: float = -1.05
const LID_SHUT: float = 1.45
## How fast it turns (radians per second) and changes pose (higher is faster).
const TURN_SPEED: float = 9.0
const POSE_SPEED: float = 12.0
## Metres climbed per pair of steps (two rungs).
const CLIMB_STRIDE: float = 0.6

var pose: Pose = Pose.STAND
## Set before adding to the tree: its size, and a number that makes it a bit
## different from other bears (fur, when it blinks and looks around).
var model_scale: float = BearSkin.BUILT_SCALE
var nature: int = 0

var _time: float = 0.0
var _body: Transform3D = Transform3D.IDENTITY  # how it moves as it breathes and walks
var _skin: BearSkin = null
var _gait: BearGait = null
var _life: BearLife = null
var _wear: BearSkin.Wear = BearSkin.Wear.TOWN
var _color: Color = Color.WHITE
var _grow: float = 1.0  # size compared to the mesh
var _block: MeshInstance3D = null
var _block_mat: StandardMaterial3D = ShapeKit.mat(Color.WHITE, 0.3)
var _yaw: float = 0.0  # turning toward this
var _turning: bool = false
var _last: Vector3 = Vector3.INF
var _amount: Dictionary[Pose, float] = {Pose.WALK: 0.0, Pose.HANG: 0.0, Pose.BUILD: 0.0, Pose.CLIMB: 0.0}  # 0..1, fades between poses
var _climbed: float = 0.0  # share of a pair of climbing steps


func _ready() -> void:
	add_to_group(GROUP)
	_build()
	_move()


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
	_life.step(delta, maxf(_amount[Pose.WALK], maxf(_amount[Pose.BUILD], _amount[Pose.CLIMB])), _someone_near())
	_move()


## Dresses it: `color` is the colour of a crew's hat and vest. Can be called
## before it is in the tree.
func wear(clothes: BearSkin.Wear, color: Color = Color.WHITE) -> void:
	_wear = clothes
	_color = color
	if _skin != null:
		var scarves: Array[Color] = BearSkin.LOOK.scarf_colors
		_skin.wear(clothes, color, scarves[0 if clothes == BearSkin.Wear.TRADER else nature % scarves.size()])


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


## Paws it has put down while walking so far (BearSounds).
func steps_taken() -> int:
	return _gait.steps


## Where its paw at x above 0 is now, in the bear's own space (for what it holds).
func paw() -> Vector3:
	return _skin.paw()


## Seconds one stride takes at `speed` m/s (the model lab films one).
func walk_cycle(speed: float) -> float:
	return _gait.cycle(speed)


func _move() -> void:
	_move_body()
	_move_head()
	_move_arms()
	for i: int in 2:
		_move_leg(i)


func _move_body() -> void:
	var work: float = _amount[Pose.BUILD]
	var walk: float = _amount[Pose.WALK]
	var hips: Vector3 = BearSkin.HIP * _grow * Vector3.UP
	var turn: Vector3 = Vector3((0.1 + sin(_time * 9.0) * 0.05) * work + 0.05 * walk,
			(_gait.feet[0].z - _gait.feet[1].z) * 0.35 * walk, _gait.lean * 0.045 - _life.shift * 0.025)
	var sway: Vector3 = Vector3((_life.shift * 0.03 - _gait.lean * 0.03) * _grow,
			(_gait.bounce * 0.022 - 0.022 * walk + (absf(sin(_time * 4.5)) * 0.03 - 0.03) * work) * _grow, 0.0)
	var tilt: Basis = Basis.from_euler(turn)
	_body = Transform3D(tilt, hips - tilt * hips + sway)
	_skin.set_bone_pose(BearSkin.BODY, _body)
	# The shoulders turn against the hips.
	_skin.turn(BearSkin.CHEST, Basis.from_euler(Vector3(0.05 * work, -turn.y * 1.9 + 0.09 * sin(_time * 9.0) * work, -turn.z * 0.7)))
	_skin.breathe(_life.breath)


func _move_head() -> void:
	var work: float = _amount[Pose.BUILD]
	var look: Vector3 = _life.look * (1.0 - 0.8 * maxf(work, _amount[Pose.CLIMB]))
	var nod: float = look.y + (0.28 + 0.06 * sin(_time * 9.0 + 0.6)) * work - 0.3 * _amount[Pose.CLIMB] \
			- 0.05 * _amount[Pose.WALK] + 0.025 * _gait.bounce
	var tilt: float = look.z + 0.09 * sin(_time * 4.5) * _amount[Pose.HANG] - _body.basis.get_euler().z * 0.3
	_skin.turn(BearSkin.HEAD, Basis.from_euler(Vector3(nod, look.x, tilt)))
	for i: int in 2:
		_skin.turn(BearSkin.EARS[i], Basis.from_euler(Vector3(0.0, _life.ears[i], _life.ears[i] * 0.4)))
		_skin.turn(BearSkin.LIDS[i], Basis(Vector3.RIGHT, lerpf(LID_OPEN, LID_SHUT, _life.blink)))


# The arms: the way each half of the arm points in every pose, mixed by how
# far the bear is into it. Given for the arm at x above 0.
func _move_arms() -> void:
	_block.position = (IN_ARMS.lerp(ON_BACK, _amount[Pose.CLIMB])) * _grow
	var rest: Array[Vector3] = BearSkin.resting()
	for i: int in 2:
		var hammer: float = sin(_time * 9.0 + i * 1.9)
		var climb: float = _climb_wave(0.5 * (1 - i))
		var turns: float = 0.4 * sin(_time * 9.0)
		var swing: Basis = Basis(Vector3.RIGHT, _gait.feet[i].z * 2.0 / _grow)
		var poses: Dictionary[Pose, Array] = {
			Pose.WALK: [swing * Vector3(0.3, -0.93, 0.0), swing * Vector3(-0.12, -0.75, 0.5)],
			Pose.HANG: [Vector3(0.9, 0.45, 0.15), Vector3(0.25 + turns, 1.0, 0.2)],
			Pose.BUILD: [Vector3(0.3, -0.55 + 0.25 * hammer, 0.7), Vector3(-0.2, 0.35 + 0.75 * hammer, 0.8)],
			Pose.CLIMB: [Vector3(0.45, 0.15 + 0.45 * climb, 0.75), Vector3(-0.15, 0.85 + 0.15 * climb, 0.45)]}
		var upper: Vector3 = rest[0]
		var lower: Vector3 = rest[1] + Vector3(0.0, 0.03 * sin(_time * 1.7), 0.0)
		for p: Pose in poses:
			var share: float = _amount[p] if p != Pose.WALK or not _block.visible else 0.0
			upper = upper.lerp((poses[p][0] as Vector3).normalized(), share)
			lower = lower.lerp((poses[p][1] as Vector3).normalized(), share)
		_skin.aim_arm(i, upper, lower)


# Paw `i` (0: x below 0) where the gait or the ladder has it, and its leg.
func _move_leg(i: int) -> void:
	var climb: float = _amount[Pose.CLIMB]
	var foot: Vector3 = _gait.feet[i]
	foot = foot.lerp(Vector3(foot.x, (_climb_wave(0.5 * i) + 1.0) * CLIMB_STRIDE * 0.25, 0.28 * _grow), climb)
	var ankle: Vector3 = foot + Vector3.UP * BearSkin.ANKLE.y * _grow
	_skin.aim_leg(i, _body, Transform3D(Basis(Vector3.RIGHT, _gait.tips[i]), ankle))


# The direction from its head to a player close by (its own space), or ZERO.
func _someone_near() -> Vector3:
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null:
		return Vector3.ZERO
	var off: Vector3 = to_local(camera.global_position) - (BearSkin.EYE * _grow) * Vector3(0.0, 1.0, 1.0)
	return off if (off * global_basis.get_scale()).length() < BearSkin.LOOK.notice_metres else Vector3.ZERO


# 1 to -1 and back over a pair of climbing steps: straight down while the paw
# holds a rung (as fast as the bear climbs), quickly up to the next one.
func _climb_wave(offset: float) -> float:
	var at: float = fposmod(_climbed + offset, 1.0)
	return 1.0 - at * 4.0 if at < 0.5 else -cos((at - 0.5) * TAU)


func _build() -> void:
	_grow = model_scale / BearSkin.BUILT_SCALE
	_gait = BearGait.new(BearSkin.ANKLE.x * _grow, 0.44 * _grow, 0.12 * _grow)
	_life = BearLife.new(nature)
	var tones: Array[Color] = BearSkin.LOOK.fur_tones
	_skin = BearSkin.make(model_scale, tones[nature % tones.size()])
	add_child(_skin)
	wear(_wear, _color)
	_block = ShapeKit.box(self, Vector3(0.45, 0.3, 0.3), _block_mat, IN_ARMS)
	_block.visible = false
