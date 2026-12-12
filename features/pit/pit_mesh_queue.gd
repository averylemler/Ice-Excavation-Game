class_name PitMeshQueue
extends RefCounted
## Which pit chunks need a new mesh, and the worker-thread jobs that build them.
## Two kinds of work:
## - urgent: chunks a chip just changed. All of them start at once.
## - background: everything around the finds when a pit is made or loaded.
##   Only a few run at a time, nearest first, so a new pit opens at once and
##   the player's own chips never wait behind hundreds of buried chunks.
## Used only by PitTerrain. Must NOT touch nodes (results are plain arrays).

## Background jobs allowed at the same time (leaves room for urgent ones).
var background_slots: int = maxi(2, OS.get_processor_count() - 1)

var _urgent: Dictionary[Vector3i, bool] = {}
var _background: Array[Vector3i] = []  # nearest first
var _background_next: int = 0
var _in_flight: Dictionary[Vector3i, int] = {}
var _results: Dictionary[Vector3i, Array] = {}  # [mesh arrays, collision faces, walk faces, buried]
var _results_mutex: Mutex = Mutex.new()


## A chip changed this chunk: rebuild it as soon as possible.
func mark(coord: Vector3i) -> void:
	_urgent[coord] = true


## Rebuild these chunks a few at a time, in this order.
func mark_background(coords: Array[Vector3i]) -> void:
	_background = coords
	_background_next = 0


## Chunks waiting or being built.
func pending() -> int:
	return _urgent.size() + (_background.size() - _background_next) + _in_flight.size()


## Starts worker jobs: every urgent chunk, then background ones up to the slots.
## `all_background` = start every background chunk too (loading screens, tests).
func dispatch(volume: PitVolume, all_background: bool = false) -> void:
	var ready: Array[Vector3i] = []
	for coord: Vector3i in _urgent.keys():
		if not _in_flight.has(coord):
			ready.append(coord)  # (one still building gets rebuilt when it lands)
	var free_slots: int = background_slots - _in_flight.size() - ready.size()
	while _background_next < _background.size() and (all_background or free_slots > 0):
		var coord: Vector3i = _background[_background_next]
		_background_next += 1
		if not _in_flight.has(coord) and not _urgent.has(coord):
			ready.append(coord)
			free_slots -= 1
	if _background_next >= _background.size():
		_background.clear()
		_background_next = 0
	if ready.is_empty():
		return
	var needed: Dictionary[Vector3i, bool] = {}
	for coord: Vector3i in ready:
		for dz: int in range(-1, 2):
			for dy: int in range(-1, 2):
				for dx: int in range(-1, 2):
					needed[coord + Vector3i(dx, dy, dz)] = true
	var keys: Array[Vector3i] = []
	keys.assign(needed.keys())
	var snap: PitVolume = volume.snapshot(keys)
	for coord: Vector3i in ready:
		_urgent.erase(coord)
		_in_flight[coord] = WorkerThreadPool.add_task(_build_on_worker.bind(snap, coord))


## Finished chunks (coords), at most max_count. Take each with take_result().
func finished(max_count: int) -> Array[Vector3i]:
	var done: Array[Vector3i] = []
	for coord: Vector3i in _in_flight.keys():
		if done.size() >= max_count:
			break
		if WorkerThreadPool.is_task_completed(_in_flight[coord]):
			WorkerThreadPool.wait_for_task_completion(_in_flight[coord])
			_in_flight.erase(coord)
			done.append(coord)
	return done


## Waits for every running job; returns their coords (take each with take_result()).
func wait_all() -> Array[Vector3i]:
	var done: Array[Vector3i] = []
	for coord: Vector3i in _in_flight.keys():
		WorkerThreadPool.wait_for_task_completion(_in_flight[coord])
		done.append(coord)
	_in_flight.clear()
	return done


## True if a finished build of this chunk is waiting to be taken.
func has_result(coord: Vector3i) -> bool:
	_results_mutex.lock()
	var found: bool = _results.has(coord)
	_results_mutex.unlock()
	return found


## The built arrays of a finished chunk: [mesh arrays, collision faces, walk
## faces, buried]. buried = the chunk's only air is inside finds' hollows (no
## one has dug to it yet; see is_buried()).
func take_result(coord: Vector3i) -> Array:
	_results_mutex.lock()
	var built: Array = _results.get(coord, [[], PackedVector3Array(), PackedVector3Array(), false])
	_results.erase(coord)
	_results_mutex.unlock()
	return built


## Waits for running jobs and forgets all work (a new pit or a load).
func clear() -> void:
	wait_all()
	_results.clear()
	_urgent.clear()
	_background.clear()
	_background_next = 0


func _build_on_worker(snap: PitVolume, coord: Vector3i) -> void:
	var c: int = snap.chunk_cells
	var c0: Vector3i = coord * c
	var region: PitRegion = snap.extract(c0 - Vector3i.ONE * 2, c0 + Vector3i.ONE * (c + 2))
	var arrays: Array = []
	var faces: PackedVector3Array = PackedVector3Array()
	var walk: PackedVector3Array = PackedVector3Array()
	var buried: bool = false
	var limit: float = PitVolume.CLAMP_CELLS * snap.cell_size
	var n: int = region.values.size()
	# All solid or all air (most neighbours of a change): no surface, skip meshing.
	if region.values.count(-limit) != n and region.values.count(limit) != n:
		var local_c0: Vector3i = c0 - (c0 - Vector3i.ONE * 2).max(Vector3i.ZERO)
		arrays = IceMesher.build_region(region, local_c0, c)
		faces = PackedVector3Array() if arrays.is_empty() else IceMesher.collision_faces(arrays)
		walk = IceMesher.build_walk_region(region, local_c0, c)
		buried = not arrays.is_empty() and is_buried(region, local_c0, c, snap.rules.soft_boxes)
	_results_mutex.lock()
	_results[coord] = [arrays, faces, walk, buried]
	_results_mutex.unlock()


## True if every air point of the chunk at local_c0 (chunk_cells wide) in
## `region` lies inside one of `boxes` (the finds' soft boxes) and below the
## original surface: a find's hollow that no dug space reaches. Any air
## outside them (dug ice, the sky, the chamber, outside the rim) = false.
static func is_buried(region: PitRegion, local_c0: Vector3i, chunk_cells: int, boxes: Array[AABB]) -> bool:
	var h: float = region.cell_size
	var lo: Vector3 = region.origin + Vector3(local_c0) * h
	var chunk_box: AABB = AABB(lo, Vector3.ONE * (chunk_cells * h))
	if chunk_box.end.y >= region.surface_y:
		return false
	var near: Array[AABB] = []
	for box: AABB in boxes:
		if box.intersects(chunk_box):
			near.append(box)
	if near.is_empty():
		return false
	var hi: Vector3i = (local_c0 + Vector3i.ONE * (chunk_cells + 1)).min(region.points)
	var vals: PackedFloat32Array = region.values
	for z: int in range(local_c0.z, hi.z):
		for y: int in range(local_c0.y, hi.y):
			for x: int in range(local_c0.x, hi.x):
				if vals[region.index(x, y, z)] <= 0.0:
					continue
				var p: Vector3 = region.origin + Vector3(x, y, z) * h
				var inside: bool = false
				for box: AABB in near:
					if box.has_point(p):
						inside = true
						break
				if not inside:
					return false
	return true
