class_name BearLife
extends RefCounted
## The small things a bear does by itself that make it look alive: it
## breathes, blinks, looks around (or at someone close by), flicks an ear and
## shifts its weight. Only numbers, no nodes: PolarBear calls step() every
## frame and puts them on the bones. Looks only. Must NOT change game state.

## How far it turns its head (radians): round, and up and down.
const TURN: float = 0.75
const NOD: float = 0.3
const BLINK_SECONDS: float = 0.17
const FLICK_SECONDS: float = 0.35

## Where the head looks: x round (to the left is above 0), y down, z tilted.
var look: Vector3 = Vector3.ZERO
## Eyelids, 0 open to 1 closed.
var blink: float = 0.0
## How far each ear turns (radians).
var ears: Array[float] = [0.0, 0.0]
## Size of the chest (1 = as built).
var breath: float = 1.0
## Which paw it leans on: -1 to 1.
var shift: float = 0.0

var _random: RandomNumberGenerator = RandomNumberGenerator.new()
var _time: float = 0.0
var _goal: Vector3 = Vector3.ZERO
var _next_look: float = 1.0
var _next_blink: float = 2.0
var _blinking: float = INF  # s since the blink began
var _next_flick: float = 3.0
var _flicking: float = INF
var _ear: int = 0
var _lean: float = 0.0
var _next_shift: float = 4.0


## `nature`: bears with another number do things at other moments.
func _init(nature: int) -> void:
	_random.seed = hash(nature + 1)
	_time = _random.randf() * 10.0


## `delta` s later. `busy`: 0 idle to 1 working hard or walking (it looks
## where it goes, breathes faster). `toward`: a direction worth looking at in
## the bear's own space, or ZERO.
func step(delta: float, busy: float, toward: Vector3) -> void:
	_time += delta * lerpf(1.0, 1.9, busy)
	breath = 1.0 + 0.012 * sin(_time * 1.7) * lerpf(1.0, 1.5, busy)
	_look_around(delta, busy, toward)
	_next_blink -= delta
	_blinking += delta
	if _next_blink <= 0.0:
		_next_blink = _random.randf_range(1.8, 6.0) if _random.randf() > 0.2 else 0.3
		_blinking = 0.0
	blink = sin(clampf(_blinking / BLINK_SECONDS, 0.0, 1.0) * PI)
	_next_flick -= delta
	_flicking += delta
	if _next_flick <= 0.0:
		_next_flick = _random.randf_range(3.0, 9.0)
		_flicking = 0.0
		_ear = _random.randi_range(0, 1)
	ears = [0.0, 0.0]
	var at: float = clampf(_flicking / FLICK_SECONDS, 0.0, 1.0)
	ears[_ear] = sin(at * TAU * 2.0) * (1.0 - at) * 0.45
	_next_shift -= delta
	if _next_shift <= 0.0:
		_next_shift = _random.randf_range(4.0, 9.0)
		_lean = _random.randf_range(-1.0, 1.0)
	shift = lerpf(shift, _lean * (1.0 - busy), 1.0 - exp(-1.3 * delta))


func _look_around(delta: float, busy: float, toward: Vector3) -> void:
	_next_look -= delta
	if _next_look <= 0.0:
		_next_look = _random.randf_range(1.5, 4.5)
		var far: float = lerpf(1.0, 0.25, busy)
		_goal = Vector3(_random.randf_range(-TURN, TURN) * 0.8, _random.randf_range(-0.12, NOD * 0.7), _random.randf_range(-0.1, 0.1)) * far
		if _random.randf() < 0.3:
			_goal = Vector3.ZERO
	var goal: Vector3 = _goal
	if toward != Vector3.ZERO:
		var round_y: float = atan2(toward.x, toward.z)
		if absf(round_y) < TURN * 1.7:  # not behind its back
			goal = Vector3(clampf(round_y, -TURN, TURN), clampf(-atan2(toward.y, Vector2(toward.x, toward.z).length()), -NOD, NOD), 0.07)
	look = look.lerp(goal, 1.0 - exp(-4.5 * delta))
