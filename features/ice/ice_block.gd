class_name IceBlock
extends IceTerrain
## The ice block in the world: owns the IceVolume (data) and the IceChunk nodes
## (meshes + collision), and keeps the chunks in sync with the data.
## Chunk meshes are rebuilt on worker threads so carving never stalls a frame.
## Must NOT decide WHO may carve (IceService does that) or know about money.

## The overlay's "litres left" scans the whole grid; refresh it at most this often.
const LITRES_CACHE_MSEC: int = 1000

@export var config: IceConfig
@export var material: Material

var volume: IceVolume = null
## Debug numbers shown on the overlay.
var last_carve_ms: float = 0.0
var last_frame_apply_ms: float = 0.0

var _chunks: Dictionary[Vector3i, IceChunk] = {}
var _chunk_count: Vector3i = Vector3i.ZERO
var _dirty: Dictionary[Vector3i, bool] = {}
var _in_flight: Dictionary[Vector3i, int] = {}
var _results: Dictionary[Vector3i, Array] = {}  # [mesh arrays, collision faces, walk faces]
var _results_mutex: Mutex = Mutex.new()
var _litres_cache: float = 0.0
var _litres_cache_msec: int = -100000


## Creates a fresh, uncarved block and builds every chunk immediately.
## cell_size 0 = use config.cell_size.
func build(block_size: Vector3, cell_size: float = 0.0) -> void:
	assert(config != null, "IceBlock needs an IceConfig")
	_wait_for_workers()
	for chunk: IceChunk in _chunks.values():
		remove_child(chunk)
		chunk.queue_free()
	_chunks.clear()
	_dirty.clear()
	volume = IceVolume.new()
	volume.setup(block_size, cell_size if cell_size > 0.0 else config.cell_size, config.padding_cells)
	_chunk_count = Vector3i((Vector3(volume.cell_count()) / config.chunk_cells).ceil())
	for z: int in _chunk_count.z:
		for y: int in _chunk_count.y:
			for x: int in _chunk_count.x:
				var chunk: IceChunk = IceChunk.new()
				chunk.setup(Vector3i(x, y, z), material)
				add_child(chunk)
				_chunks[chunk.coord] = chunk
	rebuild_all_now()


## Applies a carve to the data and schedules the touched chunks for rebuild.
func carve(op: CarveOp) -> IceCarveResult:
	var t0: int = Time.get_ticks_usec()
	var result: IceCarveResult = volume.carve(op, config.loose_piece_max_litres, config.loose_search_margin_cells)
	last_carve_ms = (Time.get_ticks_usec() - t0) / 1000.0
	_finish(result)
	return result


## Removes an arbitrary SDF shape (e.g. the specimen's own space) and schedules rebuilds.
func subtract_shape(center: Vector3, reach: float, shape_distance: Callable) -> IceCarveResult:
	var result: IceCarveResult = volume.subtract_shape(center, reach, shape_distance)
	_finish(result)
	return result


## Signed distance at a local point (see IceVolume.sample).
func sample(p: Vector3) -> float:
	return volume.sample(p)


## Size of one grid cell in metres.
func cell_size() -> float:
	return volume.cell_size


## Chips are at least min_chip_radius_cells of the grid (see DECISIONS "Tool ladder").
func min_chip_radius() -> float:
	return volume.cell_size * config.min_chip_radius_cells


## The grid as compressed bytes.
func to_bytes() -> PackedByteArray:
	return volume.to_bytes()


## Same as load_volume_bytes().
func load_bytes(data: PackedByteArray) -> bool:
	return load_volume_bytes(data)


## Replaces the ice data (from a save or the host) and rebuilds everything.
func load_volume_bytes(data: PackedByteArray) -> bool:
	_wait_for_workers()
	if not volume.from_bytes(data):
		return false
	rebuild_all_now()
	return true


## Rebuilds every chunk on this thread (used at load time, not during play).
func rebuild_all_now() -> void:
	_wait_for_workers()
	_dirty.clear()
	for chunk: IceChunk in _chunks.values():
		chunk.apply_arrays(IceMesher.build_chunk(volume, chunk.coord, config.chunk_cells),
				PackedVector3Array(), IceMesher.build_walk_faces(volume, chunk.coord, config.chunk_cells))


## Number of chunks waiting for or being rebuilt, for the debug overlay.
func pending_rebuilds() -> int:
	return _dirty.size() + _in_flight.size()


## Lines for the debug overlay's ice panel.
func debug_lines() -> PackedStringArray:
	var tris: int = 0
	for chunk: IceChunk in _chunks.values():
		tris += chunk.triangle_count()
	return PackedStringArray([
		"grid %s pts, cell %.3f m, chunks %s" % [volume.points, volume.cell_size, _chunk_count],
		"last carve %.2f ms, last mesh swap %.2f ms, pending %d" % [last_carve_ms, last_frame_apply_ms, pending_rebuilds()],
		"triangles %d, litres left %.0f" % [tris, _litres_left_cached()],
	])


func _litres_left_cached() -> float:
	var now: int = Time.get_ticks_msec()
	if now - _litres_cache_msec > LITRES_CACHE_MSEC:
		_litres_cache = volume.total_litres()
		_litres_cache_msec = now
	return _litres_cache


func _process(_delta: float) -> void:
	_apply_finished_chunks()
	_dispatch_dirty_chunks()


func _exit_tree() -> void:
	_wait_for_workers()


# Fills in the parts of the result every terrain reports: value and area.
func _finish(result: IceCarveResult) -> void:
	result.value_litres = result.total_litres()
	var lo: Vector3 = volume.point_position(result.min_point.x, result.min_point.y, result.min_point.z)
	var hi: Vector3 = volume.point_position(result.max_point.x, result.max_point.y, result.max_point.z)
	result.area = AABB(lo, hi - lo).grow(volume.cell_size)
	_mark_dirty(result)


func _mark_dirty(result: IceCarveResult) -> void:
	var c: float = float(config.chunk_cells)
	var lo: Vector3i = Vector3i(((Vector3(result.min_point) - Vector3.ONE * c) / c).ceil())
	var hi: Vector3i = Vector3i(((Vector3(result.max_point) + Vector3.ONE) / c).floor())
	lo = lo.max(Vector3i.ZERO)
	hi = hi.min(_chunk_count - Vector3i.ONE)
	for z: int in range(lo.z, hi.z + 1):
		for y: int in range(lo.y, hi.y + 1):
			for x: int in range(lo.x, hi.x + 1):
				_dirty[Vector3i(x, y, z)] = true


func _dispatch_dirty_chunks() -> void:
	if _dirty.is_empty():
		return
	var snap: IceVolume = volume.snapshot()
	for coord: Vector3i in _dirty.keys():
		if _in_flight.has(coord):
			continue  # still building an older version; rebuild again when it lands
		_dirty.erase(coord)
		_in_flight[coord] = WorkerThreadPool.add_task(_build_on_worker.bind(snap, coord))


func _build_on_worker(snap: IceVolume, coord: Vector3i) -> void:
	var arrays: Array = IceMesher.build_chunk(snap, coord, config.chunk_cells)
	var faces: PackedVector3Array = PackedVector3Array() if arrays.is_empty() else IceMesher.collision_faces(arrays)
	var walk: PackedVector3Array = IceMesher.build_walk_faces(snap, coord, config.chunk_cells)
	_results_mutex.lock()
	_results[coord] = [arrays, faces, walk]
	_results_mutex.unlock()


func _apply_finished_chunks() -> void:
	if _in_flight.is_empty():
		return
	var t0: int = Time.get_ticks_usec()
	var applied: int = 0
	for coord: Vector3i in _in_flight.keys():
		if applied >= config.max_chunk_applies_per_frame:
			break
		if (Time.get_ticks_usec() - t0) / 1000.0 > config.max_apply_ms_per_frame:
			break
		var task: int = _in_flight[coord]
		if not WorkerThreadPool.is_task_completed(task):
			continue
		WorkerThreadPool.wait_for_task_completion(task)
		_in_flight.erase(coord)
		_results_mutex.lock()
		var built: Array = _results.get(coord, [[], PackedVector3Array(), PackedVector3Array()])
		_results.erase(coord)
		_results_mutex.unlock()
		var arrays: Array = built[0]
		var faces: PackedVector3Array = built[1]
		var walk: PackedVector3Array = built[2]
		_chunks[coord].apply_arrays(arrays, faces, walk)
		applied += 1
		chunk_rebuilt.emit(coord)
	if applied > 0:
		last_frame_apply_ms = (Time.get_ticks_usec() - t0) / 1000.0


func _wait_for_workers() -> void:
	for task: int in _in_flight.values():
		WorkerThreadPool.wait_for_task_completion(task)
	_in_flight.clear()
	_results.clear()
