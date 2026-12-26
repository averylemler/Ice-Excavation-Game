class_name BearSounds
extends Node3D
## Gives every polar bear (PolarBear.GROUP: the trader, the crew, Bearville's
## families) steps, work noises and a voice, from what it is seen doing: its
## pose, its paws touching the ground and how far it climbed. A bear says hello when you walk up to it.
## Listens only. Must NOT move bears.

## Bears further than this from the camera are skipped (m).
const EARSHOT: float = 32.0
## A bear that moved more than this in one frame was moved, it didn't climb (m).
const JUMP_M: float = 1.0
## A bear working lower than this (world, m) digs ice; above it, it builds.
const IN_PIT_Y: float = -0.4

var _config: AudioConfig = AudioConfig.shared()
var _bears: Dictionary[int, Dictionary] = {}  # instance id -> {"at", "steps", "climbed", "work", "grunt", "greet", "near"}


## Bears close enough to hear right now (debug).
func heard() -> int:
	return _bears.size()


func _process(delta: float) -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null:
		return
	var seen: Dictionary[int, Dictionary] = {}
	for node: Node in get_tree().get_nodes_in_group(PolarBear.GROUP):
		var bear: PolarBear = node as PolarBear
		var far: float = bear.global_position.distance_to(camera.global_position)
		if far > EARSHOT or not bear.is_visible_in_tree():
			continue
		var id: int = bear.get_instance_id()
		var state: Dictionary = _bears.get(id, {"at": bear.global_position, "steps": bear.steps_taken(), "climbed": 0.0, "work": randf() * _config.bear_work_seconds,
			"grunt": randf_range(2.0, _config.bear_grunt_seconds.y), "greet": 0.0, "near": true})
		seen[id] = state
		_hear(bear, state, far, delta)
	_bears = seen


func _hear(bear: PolarBear, state: Dictionary, far: float, delta: float) -> void:
	var at: Vector3 = bear.global_position
	var climbed: float = absf(at.y - (state["at"] as Vector3).y)
	state["at"] = at
	state["work"] = (state["work"] as float) - delta
	state["grunt"] = (state["grunt"] as float) - delta
	state["greet"] = maxf(0.0, (state["greet"] as float) - delta)
	if state["steps"] != bear.steps_taken():
		state["steps"] = bear.steps_taken()
		Sfx.at(self, &"step_bear", at)
	if bear.pose == PolarBear.Pose.CLIMB and climbed < JUMP_M:
		state["climbed"] = (state["climbed"] as float) + climbed
		if state["climbed"] >= PolarBear.CLIMB_STRIDE * 0.5:
			state["climbed"] = 0.0
			Sfx.at(self, &"step_ladder", at + Vector3.UP)
	elif bear.pose == PolarBear.Pose.BUILD and state["work"] <= 0.0:
		state["work"] = _config.bear_work_seconds * randf_range(0.8, 1.25)
		Sfx.at(self, &"bear_dig" if at.y < IN_PIT_Y else &"hammer", at + Vector3.UP * 0.8)
	var mouth: Vector3 = at + Vector3.UP * 1.5
	var near: bool = far <= _config.bear_greet_distance
	if near and not state["near"] and state["greet"] <= 0.0:
		state["greet"] = _config.bear_greet_seconds
		state["grunt"] = randf_range(_config.bear_grunt_seconds.x, _config.bear_grunt_seconds.y)
		Sfx.at(self, &"bear_happy", mouth)
	state["near"] = near
	if state["grunt"] <= 0.0:
		var waving: bool = bear.pose == PolarBear.Pose.HANG  # it wants to show you a find
		state["grunt"] = randf_range(_config.bear_grunt_seconds.x, _config.bear_grunt_seconds.y) * (0.35 if waving else 1.0)
		Sfx.at(self, &"bear_happy" if waving else &"bear_grunt", mouth)
