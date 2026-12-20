class_name PitAirMap
extends Node
## Which pit chunks can be seen from where the camera is (BUGS B-028, Avery:
## "fix the root cause so any similar circumstances have lag prevented").
## The ice is opaque to other ice: the view through it only shows opaque
## things (finds, rock), never another ice surface (ice shader pass 4). So a
## sealed pocket of air inside the ice (a find's hollow nobody has dug to, a
## hidden cave, a tunnel a cave-in closed off) can never be seen from outside
## it, yet each one was drawn every frame with the full ice shader. Deep in
## the pit, looking at a wall, that was most of the ice on screen.
## This splits the air of every meshed chunk into blocks (air_block_cells
## wide), joins touching air blocks into pockets on a worker thread, and
## marks which pockets reach the open air (the sky, the chamber, outside the
## rim). While the camera is in the open air, a chunk is drawn only if one of
## its air blocks belongs to an open pocket. Anywhere else (inside a sealed
## pocket, or in the ice) everything is drawn, as before.
## Errs on the side of drawing: blocks overlap by a grid point, any air in a
## block counts, and chunks changed since the last pass are always drawn.
## Child of PitTerrain. Reads the volume; must NOT change it.

## Emitted when chunks should be shown or hidden (call is_drawn() per chunk).
signal drawn_changed

## Label of the open air (the sky, the chamber, outside the rim).
const OPEN: int = 0
const SOLID: int = -1

var _terrain: PitTerrain = null
var _block: int = 4
var _per: int = 4
## Air flags per node chunk (_per^3 bytes, 1 = air). Owned by the worker while a pass runs.
var _flags: Dictionary[Vector3i, PackedByteArray] = {}
## Labels per node chunk from the last pass (_per^3, SOLID / OPEN / a pocket).
var _labels: Dictionary[Vector3i, PackedInt32Array] = {}
## Chunks with an air block in the open air, from the last pass.
var _open: Dictionary[Vector3i, bool] = {}
## Unchanged chunk -> holds open air (PitAirPass.is_open_type), per pit.
var _open_type: Dictionary[Vector3i, bool] = {}
## Chunks changed since the pass that is running or about to run: drawn.
var _dirty: Dictionary[Vector3i, bool] = {}
var _all_dirty: bool = true
var _all_running: bool = false
var _running: Dictionary[Vector3i, bool] = {}
var _task: int = -1
var _job: PitAirPass = null  # kept alive while its task runs
var _result: Array = []  # [labels, open, ms, ...] written by the worker
var _wait: float = 0.0
var _camera_open: bool = false
var _passes: int = 0
var _last_ms: float = 0.0
var _last_info: String = ""
## Main-thread ms of the last pass start (debug).
var start_ms: float = 0.0
var _apply_ms: float = 0.0
var _hidden: int = 0
## Off = draw every chunk (cheat pit_sealed, to compare).
var enabled: bool = true


## Follows `terrain`'s ice. Call after terrain.build().
func bind(terrain: PitTerrain) -> void:
	_finish_task()
	_terrain = terrain
	_block = maxi(1, terrain.config.air_block_cells)
	_per = maxi(1, terrain.volume.chunk_cells / _block)
	_flags.clear()
	_labels.clear()
	_open.clear()
	_open_type.clear()
	_dirty.clear()
	_all_dirty = true
	drawn_changed.emit()


## The ice of chunk `coord` changed: it is drawn (is_drawn) until a pass
## has seen it. The caller shows its node itself.
func mark_changed(coord: Vector3i) -> void:
	_dirty[coord] = true


## Every chunk changed (a new or loaded pit).
func mark_all_changed() -> void:
	_all_dirty = true
	drawn_changed.emit()


## True if the chunk at `coord` should be drawn now.
func is_drawn(coord: Vector3i) -> bool:
	if not enabled or not _camera_open or _all_dirty or _all_running or _dirty.has(coord) or _running.has(coord):
		return true
	return _open.has(coord) or not _labels.has(coord)


## Chunks hidden and ms taken by the last show/hide update (debug).
func set_hidden_count(n: int, ms: float) -> void:
	_hidden = n
	_apply_ms = ms


## Lines for the debug overlay's ice panel.
func debug_lines() -> PackedStringArray:
	return PackedStringArray(["sealed pockets: %s, camera in open air %s, %d chunks hidden, %d passes, last %.0f ms (%s), start %.1f ms, show/hide %.1f ms" % [
		"on" if enabled else "OFF", _camera_open, _hidden, _passes, _last_ms, _last_info, start_ms, _apply_ms]])


## Updates from the camera's pit-space position; starts a pass when needed.
func update(camera_pit: Vector3, delta: float) -> void:
	if _terrain == null:
		return
	_wait -= delta
	if _task >= 0 and WorkerThreadPool.is_task_completed(_task):
		_collect()
	var cam_open: bool = _label_at(camera_pit) == OPEN
	if cam_open != _camera_open:
		_camera_open = cam_open
		drawn_changed.emit()
	if _task < 0 and _wait <= 0.0 and (_all_dirty or not _dirty.is_empty()):
		_wait = 1.0 / maxf(_terrain.config.air_map_updates_per_second, 0.1)
		_start_pass()


## Runs a pass now and waits for it (tests).
func update_now(camera_pit: Vector3) -> void:
	if _task >= 0:
		_collect()
	if _all_dirty or not _dirty.is_empty():
		_start_pass()
	_wait = 0.0
	if _task >= 0:
		_collect()
	update(camera_pit, 0.0)


func _exit_tree() -> void:
	_finish_task()


# Takes the finished pass's result.
func _collect() -> void:
	_finish_task()
	_job = null
	if _result.size() < 6:
		return  # the pass failed: keep drawing as before
	_labels = _result[0]
	_open = _result[1]
	_passes += 1
	_last_ms = _result[2]
	_last_info = "flags %.0f ms for %d of %d chunks" % [_result[3], _result[4], _result[5]]
	_running.clear()
	_all_running = false
	drawn_changed.emit()


func _finish_task() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1


# True if the chunk at `key`, while unchanged, holds open air (cached per pit).
func _is_open_type(key: Vector3i) -> bool:
	var known: Variant = _open_type.get(key)
	if known == null:
		known = PitAirPass.is_open_type(_terrain.volume, key)
		_open_type[key] = known
	return known


# Label of the air at a pit-space point: OPEN, a pocket, or SOLID (in the ice).
func _label_at(p: Vector3) -> int:
	var v: PitVolume = _terrain.volume
	var g: Vector3i = Vector3i((p / v.cell_size).round())
	var key: Vector3i = Vector3i(floori(float(g.x) / v.chunk_cells), floori(float(g.y) / v.chunk_cells), floori(float(g.z) / v.chunk_cells))
	if g.y >= v.points.y or (not v.is_changed(key) and _is_open_type(key)):
		return OPEN
	var labels: PackedInt32Array = _labels.get(key, PackedInt32Array())
	if labels.is_empty():
		return SOLID if v.get_point(g.x, g.y, g.z) <= 0.0 else OPEN  # not in a pass yet: assume open
	var l: Vector3i = (g - key * v.chunk_cells) / _block
	return labels[l.x + _per * (l.y + _per * l.z)]


func _start_pass() -> void:
	var t0: int = Time.get_ticks_usec()
	var v: PitVolume = _terrain.volume
	var nodes: Dictionary[Vector3i, bool] = {}
	for key: Vector3i in v.changed_chunks():
		nodes[key] = true
	var t1: int = Time.get_ticks_usec()
	for key: Vector3i in _terrain.meshed_chunks():
		if not nodes.has(key) and not _is_open_type(key):
			nodes[key] = true
	var t2: int = Time.get_ticks_usec()
	var redo: Array[Vector3i] = []
	for key: Vector3i in nodes:
		if _all_dirty or _dirty.has(key) or not _flags.has(key):
			redo.append(key)
	# Flags read the chunk's points and the first plane of its +x/+y/+z neighbours.
	var need: Dictionary[Vector3i, bool] = {}
	for key: Vector3i in redo:
		for d: Vector3i in [Vector3i.ZERO, Vector3i(1, 0, 0), Vector3i(0, 1, 0), Vector3i(0, 0, 1),
				Vector3i(1, 1, 0), Vector3i(1, 0, 1), Vector3i(0, 1, 1), Vector3i(1, 1, 1)]:
			need[key + d] = true
	var keys: Array[Vector3i] = []
	keys.assign(need.keys())
	for key: Vector3i in _flags.keys():
		if not nodes.has(key):
			_flags.erase(key)
	_running = _dirty.duplicate()
	_all_running = _all_dirty
	_dirty.clear()
	_all_dirty = false
	var t3: int = Time.get_ticks_usec()
	var snap: PitVolume = v.snapshot(keys)
	var t4: int = Time.get_ticks_usec()
	_job = PitAirPass.new(snap, nodes, redo, _flags, _block, _open_type)
	_result = []
	_task = WorkerThreadPool.add_task(_job.run.bind(_result))
	start_ms = (Time.get_ticks_usec() - t0) / 1000.0
