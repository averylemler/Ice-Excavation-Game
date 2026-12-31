class_name BearGait
extends RefCounted
## Where a bear's two feet are while it walks. The feet follow the ground the
## bear really covers: a planted foot stays where it landed until the body has
## moved past it, then swings to its next spot, at any speed. When the bear
## stops or turns, its feet step back under it. Looks only, no nodes: PolarBear
## calls step() every frame and puts its paws where `feet` says.
## Must NOT change game state.

## Slower than this (m/s) the bear is standing.
const STILL: float = 0.12
## A bear that covers no ground for this long (s) has stopped.
const PAUSE: float = 0.1
## A jump longer than this in one frame (m) is not a step: the feet go along.
const TELEPORT: float = 1.0
## How long a foot takes to step back under a standing bear (s).
const SETTLE_SECONDS: float = 0.2
## A standing bear's foot this far from its spot (m) steps back to it.
const SETTLE_DISTANCE: float = 0.04
## Furthest a foot can be from its spot (m).
const MAX_REACH: float = 0.5
## Share of a stride each foot is on the ground: strolling, and jogging (two
## short hops a stride), and the speeds (m/s) for each.
const WALK_GROUND: float = 0.6
const JOG_GROUND: float = 0.42
const WALK_SPEED: float = 1.0
const JOG_SPEED: float = 2.2

## The feet: x left and right of the middle, y lift, z ahead (m, bear's space).
var feet: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
## How far each foot tips toe down (radians).
var tips: Array[float] = [0.0, 0.0]
## How high the body rides (-1 to 1, twice a stride) and which way it leans
## (-1 to 1, toward the planted foot); 0 while standing.
var bounce: float = 0.0
var lean: float = 0.0
## Paws put down since the start, while walking (BearSounds: one step each).
var steps: int = 0

var _homes: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _step: float = 0.0  # m the body moves over one planted foot
var _lift: float = 0.0
var _planted: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]  # world: where a foot stands, or left the ground
var _in_air: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]  # world: where a swinging foot is
var _swing: Array[float] = [-1.0, -1.0]  # 0..1 through the air, -1 on the ground
var _lifted_at: Array[float] = [0.0, 0.0]  # share of the stride at which it left
var _last: Vector3 = Vector3.INF
var _phase: float = 0.0
var _speed: float = 0.0
var _paused: float = 0.0  # s without moving
var _energy: float = 0.0  # 0 standing, 1 walking: fades bounce and lean


## `side`: how far left and right the feet stand (m), `step_length`: how far
## the body moves over a planted foot (m), `lift`: how high a foot swings (m).
func _init(side: float, step_length: float, lift: float) -> void:
	_homes = [Vector3(-side, 0.0, 0.0), Vector3(side, 0.0, 0.0)]
	_step = step_length
	_lift = lift
	feet = _homes.duplicate()


## Share of a stride each foot is on the ground at `speed` (m/s).
static func ground_share(speed: float) -> float:
	return lerpf(WALK_GROUND, JOG_GROUND, clampf(inverse_lerp(WALK_SPEED, JOG_SPEED, speed), 0.0, 1.0))


## Seconds one stride (both feet) takes at `speed` (m/s).
func cycle(speed: float) -> float:
	return _step / ground_share(speed) / maxf(speed, 0.01)


## Where foot `i` stands when the bear does (bear's space).
func home(i: int) -> Vector3:
	return _homes[i]


## Moves the feet for a bear that is now at `body` (world), `delta` s later.
func step(body: Transform3D, delta: float) -> void:
	var moved: Vector3 = (body.origin - _last) * Vector3(1.0, 0.0, 1.0)
	var far: bool = not _last.is_finite() or body.origin.distance_to(_last) > TELEPORT
	_last = body.origin
	if far:
		plant(body)
		return
	if delta <= 0.0:
		return
	var speed: float = moved.length() / delta
	_paused = 0.0 if speed > STILL else _paused + delta
	if speed > STILL:
		_walk(body, moved, speed, delta)
	elif _speed == 0.0 or _paused > PAUSE:
		_settle(body, delta)
	else:
		_hold()
	_energy = move_toward(_energy, 1.0 if _speed > 0.0 else 0.0, delta * 6.0)
	var air: float = 1.0 - ground_share(_speed)
	var mid: float = _phase - air * 0.5  # 0: the first foot is mid swing
	# Strolling the body is highest over the planted foot, jogging between steps.
	bounce = cos(mid * TAU * 2.0) * (1.0 if air < 0.5 else -1.0) * _energy
	lean = cos(mid * TAU) * _energy
	for i: int in 2:
		_place(i, body)


## Puts both feet under the bear at once.
func plant(body: Transform3D) -> void:
	_speed = 0.0
	_energy = 0.0
	bounce = 0.0
	lean = 0.0
	for i: int in 2:
		_swing[i] = -1.0
		_planted[i] = body * _homes[i]
		feet[i] = _homes[i]
		tips[i] = 0.0


func _walk(body: Transform3D, moved: Vector3, speed: float, delta: float) -> void:
	if _speed == 0.0:  # sets off: the first foot swings, and lands as the other has to leave
		_speed = speed
		_phase = 0.5 - ground_share(speed) * 0.5
	_speed = lerpf(_speed, speed, 1.0 - exp(-10.0 * delta))
	var ground: float = ground_share(_speed)
	var stride: float = _step / ground
	var air: float = 1.0 - ground
	_phase = fposmod(_phase + moved.length() / stride, 1.0)
	var ahead: Vector3 = moved.normalized()
	for i: int in 2:
		var at: float = fposmod(_phase - 0.5 * i, 1.0)
		var spot: Vector3 = body * _homes[i]
		if at < air:
			if _swing[i] < 0.0:
				_lifted_at[i] = at
			_swing[i] = clampf(inverse_lerp(_lifted_at[i], air, at), 0.0, 1.0)
			var lands: Vector3 = spot + ahead * (_step * 0.5 + (air - at) * stride)
			_in_air[i] = _planted[i].lerp(lands, smoothstep(0.0, 1.0, _swing[i]))
			feet[i] = _in_air[i]
		else:
			if _swing[i] >= 0.0:
				_planted[i] = spot + ahead * (_step * 0.5 - (at - air) * stride)
				_swing[i] = -1.0
				steps += 1
			feet[i] = _planted[i]


# Between two moves of a walking bear: every foot stays where it is.
func _hold() -> void:
	for i: int in 2:
		feet[i] = _planted[i] if _swing[i] < 0.0 else _in_air[i]


# Standing: feet that are off their spot step back, one at a time.
func _settle(body: Transform3D, delta: float) -> void:
	if _speed > 0.0:  # it just stopped: feet in the air go home from where they are
		_speed = 0.0
		for i: int in 2:
			if _swing[i] >= 0.0:
				_planted[i] = _in_air[i]
				_swing[i] = 0.0
	for i: int in 2:
		var spot: Vector3 = body * _homes[i]
		var off: float = ((_planted[i] - spot) * Vector3(1.0, 0.0, 1.0)).length()
		if _swing[i] < 0.0 and off > SETTLE_DISTANCE and _swing[1 - i] < 0.0:
			_swing[i] = 0.0
		if _swing[i] >= 0.0:
			_swing[i] += delta / SETTLE_SECONDS
			if _swing[i] >= 1.0:
				_planted[i] = spot
				_swing[i] = -1.0
		feet[i] = _planted[i] if _swing[i] < 0.0 else _planted[i].lerp(spot, smoothstep(0.0, 1.0, _swing[i]))


# From the world to the bear's space, with the foot lifted while it swings.
func _place(i: int, body: Transform3D) -> void:
	var off: Vector3 = body.affine_inverse() * feet[i] - _homes[i]
	off.y = 0.0  # the ground is where the bear is
	var up: float = sin(maxf(_swing[i], 0.0) * PI)
	feet[i] = _homes[i] + off.limit_length(MAX_REACH) + Vector3.UP * _lift * up
	tips[i] = 0.4 * sin(maxf(_swing[i], 0.0) * TAU) * up
