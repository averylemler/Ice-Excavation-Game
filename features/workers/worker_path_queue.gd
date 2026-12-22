class_name WorkerPathQueue
extends RefCounted
## Finds bears' paths a little at a time, so a long search never freezes the
## game: one search took 100 to 400 ms, and ran in a single frame each time
## a hauler set out (BUGS B-052). Ask with request(), then look with take()
## on later frames. One search runs at a time, in the order they were asked.
## Owned by WorkerService (host), which calls step() every frame.
## Must NOT change game state.

## Finished paths nobody took are dropped once there are more than this.
const KEEP_FINISHED: int = 16

## Debug: searches finished, and the longest single step (ms).
var finished_count: int = 0
var worst_step_ms: float = 0.0

var _paths: WorkerPaths = null
var _waiting: Dictionary[StringName, Array] = {}  # key -> [from, to, ladders], oldest first
var _now: WorkerPaths = null
var _now_key: StringName = &""
var _done: Dictionary[StringName, Dictionary] = {}


## `paths` = the bears' pathfinder; searches share its map of floors.
func setup(paths: WorkerPaths) -> void:
	_paths = paths


## Asks for a path from `from` to `to` (world), known as `key` until taken.
## Asking again for a key that is already waiting or done does nothing.
func request(key: StringName, from: Vector3, to: Vector3, ladders: Array[Dictionary]) -> void:
	if not is_known(key):
		_waiting[key] = [from, to, ladders.duplicate()]  # (ladders may change meanwhile)


## True from request() until take() hands the path over.
func is_known(key: StringName) -> bool:
	return key == _now_key or _waiting.has(key) or _done.has(key)


## The finished path (see WorkerPaths), or an empty Dictionary while the
## search is still waiting or running.
func take(key: StringName) -> Dictionary:
	var path: Dictionary = _done.get(key, {})
	_done.erase(key)
	return path


## Forgets every search (a new pit).
func clear() -> void:
	_waiting.clear()
	_done.clear()
	_now = null
	_now_key = &""


## Works on the oldest request for about `budget_ms`.
func step(budget_ms: float) -> void:
	if _now == null:
		if _waiting.is_empty():
			return
		_now_key = _waiting.keys()[0]
		var ask: Array = _waiting[_now_key]
		_waiting.erase(_now_key)
		_now = _paths.fork()
		var ladders: Array[Dictionary] = ask[2]
		_now.begin(ask[0] as Vector3, ask[1] as Vector3, ladders)
	var t0: int = Time.get_ticks_usec()
	var done: bool = _now.advance(budget_ms)
	worst_step_ms = maxf(worst_step_ms, (Time.get_ticks_usec() - t0) / 1000.0)
	if not done:
		return
	if _done.size() >= KEEP_FINISHED:
		_done.erase(_done.keys()[0])
	_done[_now_key] = _now.result
	_now = null
	_now_key = &""
	finished_count += 1


## Finishes every search now, however long it takes: for tests and
## screenshot tools, which don't wait for frames. Never call it in play.
func finish_all() -> void:
	while _now != null or not _waiting.is_empty():
		step(INF)


## One line for the "Bear workers" debug panel.
func debug_line() -> String:
	return "path searches: %d done, %d waiting, worst step %.1f ms" % [
		finished_count, _waiting.size() + int(_now != null), worst_step_ms]
