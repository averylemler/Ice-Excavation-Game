class_name MachineSounds
extends Node3D
## What the machines sound like: Ice Robots boring and firing their ice,
## belts, the Block Compactor's press, Ice Polishers, the bucket lift's and
## the rescue tether's winch, and the camp heater. Hums are SoundLoops held
## while the service says the machine runs. Listens only, on every PC.
## Must NOT change game state.

## Seconds between looks at which machines are running.
const LOOK_SECONDS: float = 0.2

var _config: AudioConfig = AudioConfig.shared()
var _loops: SoundLoops = null
var _heater: Node3D = null
var _tether: Tether = null
var _wait: float = 0.0
var _belts: Dictionary[String, float] = {}  # line source -> seconds its belt still runs
var _winch_left: float = 0.0


## Follows the machines' services. `heater` is the camp heater (may be null).
func bind(loops: SoundLoops, heater: Node3D) -> void:
	_loops = loops
	_heater = heater
	GameSession.robots.launched.connect(_on_launched)
	GameSession.conveyor.load_released.connect(_on_load_released)
	GameSession.conveyor.block_pressed.connect(func(id: int, _dollars: int) -> void: _at_machine("c:%d" % id, &"press"))
	GameSession.conveyor.sold_at.connect(func(sink: String, _dollars: int) -> void: _at_machine(sink, &"coins", -8.0))
	GameSession.machines.bucket_changed.connect(_on_bucket_changed)


## The local player's rescue tether.
func set_tether(tether: Tether) -> void:
	_tether = tether


## Lines for the debug overlay's "Sound" panel.
func debug_lines() -> PackedStringArray:
	return PackedStringArray(["belts running: %s  winch %.1f s" % [", ".join(PackedStringArray(_belts.keys())), _winch_left]])


func _process(delta: float) -> void:
	_winch_left = maxf(0.0, _winch_left - delta)
	for source: String in _belts.keys():
		_belts[source] -= delta
		if _belts[source] <= 0.0:
			_belts.erase(source)
	_wait -= delta
	if _wait > 0.0 or _loops == null:
		return
	_wait = LOOK_SECONDS
	if is_instance_valid(_heater):
		_loops.hold("heater", &"heater", _heater.global_position)
	if is_instance_valid(_tether) and _tether.is_pulling():
		_loops.hold("tether", &"winch", (_tether.get_parent() as Node3D).global_position + Vector3.UP * 2.0)
	_hold_robots()
	_hold_lines()


func _hold_robots() -> void:
	var robots: RobotService = GameSession.robots
	if robots == null:
		return
	for i: int in robots.robots.size():
		var robot: Dictionary = robots.robots[i]
		if not robot["done"] and (robot["bin"] as float) < robots.config.bin_capacity - 0.01 and robots.works_now(i):
			_loops.hold("robot %d" % i, &"robot", robots.robot_world(i) + Vector3.UP * 0.6)


# Belts with ice on them (heard from their nearest point), polishers, the lift.
func _hold_lines() -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null or GameSession.conveyor == null:
		return
	var ear: Vector3 = camera.global_position
	for source: String in _belts:
		var points: PackedVector3Array = GameSession.conveyor.line_from(source)["points"]
		if points.size() >= 2:
			_loops.hold("belt " + source, &"belt", nearest_on(points, ear) + Vector3.UP * AutomationModels.BELT_HEIGHT)
	for m: Dictionary in GameSession.line_machines.machines:
		var ready: float = m["ready"]
		if m["kind"] == LineMachineList.POLISHER and (m["litres"] as float) - ready > 0.01 \
				and ready + _config_of_lines().block_litres <= _config_of_lines().polisher_stock_litres + 0.01:
			_loops.hold("polisher %d" % m["id"], &"polisher", (m["pos"] as Vector3) + Vector3.UP)
	if _winch_left > 0.0:
		var foot: Vector3 = GameSession.machines.bucket_world()
		var top: Vector3 = Vector3(foot.x, MachineView.CRANE_HEIGHT, foot.z)
		_loops.hold("lift", &"winch", nearest_on(PackedVector3Array([foot, top]), ear))


## The point on the line through `points` closest to `ear`.
static func nearest_on(points: PackedVector3Array, ear: Vector3) -> Vector3:
	var best: Vector3 = points[0]
	for i: int in points.size() - 1:
		var p: Vector3 = Geometry3D.get_closest_point_to_segment(ear, points[i], points[i + 1])
		if p.distance_squared_to(ear) < best.distance_squared_to(ear):
			best = p
	return best


func _config_of_lines() -> AutomationConfig:
	return GameSession.line_machines.config


func _on_launched(index: int, _amount: float, seconds: float, to: Vector3) -> void:
	if index < GameSession.robots.robots.size():
		Sfx.at(self, &"robot_launch", GameSession.robots.robot_world(index) + Vector3.UP * 1.2)
	_later(seconds, &"ice_clatter", AutomationView.hopper_mouth(to))


func _on_load_released(source: String, _amount: float, seconds: float, form: int) -> void:
	var still: float = _belts.get(source, 0.0)
	_belts[source] = maxf(still, seconds + _config.belt_hold)
	var points: PackedVector3Array = GameSession.conveyor.line_from(source)["points"]
	if not points.is_empty():
		_later(seconds, &"ice_clatter" if form == IceLoad.Form.LOOSE else &"block_thud",
				points[points.size() - 1] + Vector3.UP * AutomationModels.BELT_HEIGHT)


func _on_bucket_changed(_litres: float, phase: int, seconds: float) -> void:
	if phase == MachineService.Phase.BOTTOM:
		_winch_left = 0.0
		return
	if _winch_left <= 0.0:
		Sfx.at(self, &"block_thud", GameSession.machines.bucket_world())
	_winch_left = seconds


func _at_machine(key: String, id: StringName, volume_db: float = 0.0) -> void:
	var at: Vector3 = GameSession.conveyor.machine_pos(key)
	if at != Vector3.INF:
		Sfx.at(self, id, at + Vector3.UP, volume_db)


# Plays `id` at `at` in `seconds` (ice in the air or on a belt gets there then).
func _later(seconds: float, id: StringName, at: Vector3) -> void:
	get_tree().create_timer(maxf(seconds, 0.01)).timeout.connect(_arrive.bind(id, at))


func _arrive(id: StringName, at: Vector3) -> void:
	Sfx.at(self, id, at)
