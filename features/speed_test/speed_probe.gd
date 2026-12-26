class_name SpeedProbe
extends Node
## Measures one place of the speed test: how long the game's own work takes in
## every frame, and what the graphics card draws. Calls the place's step() on
## every physics step. Must NOT decide what is fast enough (SpeedTarget does).
##
## Work = from the start of a frame's first physics step to the end of every
## node's _process(). Waiting for the screen or the graphics card is not in it,
## so it means the same with and without a window.

signal finished()

const STEPS_PER_SECOND: float = 60.0
const EDGE_PRIORITY: int = 1000000
const COUNT_EVERY: int = 120

var scenario: SpeedScenario = null
## False with no graphics (headless) : nothing drawn to measure.
var drawing: bool = false
## False on a software renderer: count what is drawn, but don't time it, and
## draw only one frame in COUNT_EVERY (each takes a second or more there).
var time_drawing: bool = false

var _warm_up: int = 0
var _total: int = 0
var _steps: int = 0
var _frame_start: int = 0  # usec, 0 = no physics step yet this frame
var _process_start: int = 0
var _last_end: int = 0
var _physics_ms: float = 0.0
var _work: PackedFloat32Array = PackedFloat32Array()
var _frame: PackedFloat32Array = PackedFloat32Array()
var _physics_sum: float = 0.0
var _process_sum: float = 0.0
var _measured_steps: int = 0
var _gpu: PackedFloat32Array = PackedFloat32Array()
var _setup: PackedFloat32Array = PackedFloat32Array()
var _calls: PackedFloat32Array = PackedFloat32Array()
var _triangles: PackedFloat32Array = PackedFloat32Array()
var _rebuilt: int = 0
var _drew_last_frame: bool = false


## Starts: `warm_up` then `seconds` of measuring; emits `finished`.
func start(p_scenario: SpeedScenario, warm_up: float, seconds: float) -> void:
	scenario = p_scenario
	_warm_up = roundi(warm_up * STEPS_PER_SECOND)
	_total = _warm_up + roundi(seconds * STEPS_PER_SECOND)
	process_priority = EDGE_PRIORITY  # last in the frame
	process_physics_priority = -EDGE_PRIORITY  # first in the step
	get_tree().physics_frame.connect(_on_physics_frame)
	get_tree().process_frame.connect(_on_process_frame)
	scenario.rig.terrain.chunk_rebuilt.connect(_on_chunk_rebuilt)
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), time_drawing)


## What was measured, by metric name (see README.md for each).
func numbers() -> Dictionary:
	var frames: int = maxi(_work.size(), 1)
	var out: Dictionary = {}
	if time_drawing or not drawing:
		out["work_ms"] = _physics_sum / maxi(_measured_steps, 1) + _process_sum / frames
		out["stutter_ms"] = percentile(_work, 0.99)
		out["worst_ms"] = percentile(_work, 1.0)
		out["chunks_rebuilt"] = float(_rebuilt)
		out["memory_mb"] = OS.get_static_memory_usage() / 1048576.0
	if drawing:
		out["draw_calls"] = percentile(_calls, 0.5)
		out["triangles"] = percentile(_triangles, 0.5)
	if time_drawing:
		var total: float = 0.0
		for ms: float in _frame:
			total += ms
		out["frame_ms"] = total / maxi(_frame.size(), 1)
		out["slow_frame_ms"] = percentile(_frame, 0.99)
		out["gpu_ms"] = percentile(_gpu, 0.5)
		out["draw_setup_ms"] = percentile(_setup, 0.5)
	return out


## The value `share` of the way through the sorted samples (0.5 = median).
static func percentile(samples: PackedFloat32Array, share: float) -> float:
	if samples.is_empty():
		return 0.0
	var sorted: PackedFloat32Array = samples.duplicate()
	sorted.sort()
	return sorted[clampi(ceili(share * sorted.size()) - 1, 0, sorted.size() - 1)]


func _measuring() -> bool:
	return _steps > _warm_up


func _on_physics_frame() -> void:
	if _frame_start == 0:
		_frame_start = Time.get_ticks_usec()


func _physics_process(_delta: float) -> void:
	if scenario == null or _steps >= _total:
		return
	scenario.step(_steps)
	_steps += 1
	if drawing and not time_drawing:
		get_viewport().disable_3d = _steps % COUNT_EVERY != 0
	if _measuring():
		_measured_steps += 1


func _on_process_frame() -> void:
	_process_start = Time.get_ticks_usec()
	_physics_ms = (_process_start - _frame_start) / 1000.0 if _frame_start > 0 else 0.0
	_frame_start = 0


func _process(_delta: float) -> void:
	if scenario != null and _process_start > 0:
		_end_frame.call_deferred()  # after what other nodes deferred too


func _end_frame() -> void:
	var now: int = Time.get_ticks_usec()
	if _measuring() and _last_end > 0:
		var process_ms: float = (now - _process_start) / 1000.0
		_work.append(_physics_ms + process_ms)
		_physics_sum += _physics_ms
		_process_sum += process_ms
		_frame.append((now - _last_end) / 1000.0)
		if _drew_last_frame:
			_calls.append(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
			_triangles.append(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
		if time_drawing:
			var view: RID = get_viewport().get_viewport_rid()
			_gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(view))
			_setup.append(RenderingServer.viewport_get_measured_render_time_cpu(view))
	_last_end = now
	_drew_last_frame = drawing and not get_viewport().disable_3d  # drawing comes after this
	if _steps >= _total and scenario != null:
		scenario = null
		finished.emit()


func _on_chunk_rebuilt(_coord: Vector3i) -> void:
	if _measuring():
		_rebuilt += 1
