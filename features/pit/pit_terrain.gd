class_name PitTerrain
extends IceTerrain
## The open pit in the world: owns the PitVolume (data), one IceChunk node per
## chunk that was ever dug near (meshed on worker threads), and the PitSurface
## sheet that draws all untouched flat ice cheaply. Its local space is pit
## space; finds (Specimen nodes) are its children.
## Must NOT decide who may carve (IceService) or know about money.

## Emitted on every peer after the ice changed (carve, load, new pit).
signal ice_changed(area: AABB)

@export var config: PitConfig
## Loose-piece and mesh-swap limits are shared with the single block.
@export var ice_config: IceConfig
@export var material: Material

var volume: PitVolume = PitVolume.new()
## Debug numbers shown on the overlay.
var last_carve_ms: float = 0.0
var last_frame_apply_ms: float = 0.0

var _surface: PitSurface = PitSurface.new()
var _chunks: Dictionary[Vector3i, IceChunk] = {}
var _dirty: Dictionary[Vector3i, bool] = {}
var _in_flight: Dictionary[Vector3i, int] = {}
var _results: Dictionary[Vector3i, Array] = {}  # [mesh arrays, collision faces, walk faces]
var _results_mutex: Mutex = Mutex.new()


func _ready() -> void:
	add_child(_surface)


## Makes a fresh, untouched pit. Finds are hollowed out afterwards by the level.
func build() -> void:
	assert(config != null and ice_config != null, "PitTerrain needs a PitConfig and an IceConfig")
	_wait_for_workers()
	for chunk: IceChunk in _chunks.values():
		remove_child(chunk)
		chunk.queue_free()
	_chunks.clear()
	_dirty.clear()
	volume = PitVolume.new()
	volume.setup(config)
	_surface.setup(volume, material)


## Ice within these pit-space boxes can be cut by any tool (around finds).
func set_soft_boxes(boxes: Array[AABB]) -> void:
	volume.rules.soft_boxes = boxes


## Pit-space height of the original surface.
func surface_y() -> float:
	return volume.surface_y


## Index of the layer at a pit-space height.
func layer_index_at(y: float) -> int:
	return volume.rules.layer_index_at(y)


## Highest ice point below `top` in the column at pit-space (x, z), or -1 if
## the column is dug to bedrock. Same answer on every PC (reads the data).
func floor_height(x: float, z: float, top: float) -> float:
	var h: float = volume.cell_size
	var y: float = minf(top, volume.surface_y)
	while y > 0.0:
		if volume.sample(Vector3(x, y, z)) < 0.0:
			return y
		y -= h
	return -1.0


func carve(op: CarveOp) -> IceCarveResult:
	var t0: int = Time.get_ticks_usec()
	var result: IceCarveResult = volume.carve(op, ice_config.loose_piece_max_litres, ice_config.loose_search_margin_cells)
	last_carve_ms = (Time.get_ticks_usec() - t0) / 1000.0
	_mark_dirty(result)
	return result


func subtract_shape(center: Vector3, reach: float, shape_distance: Callable) -> IceCarveResult:
	var result: IceCarveResult = volume.subtract_shape(center, reach, shape_distance)
	_mark_dirty(result)
	return result


func sample(p: Vector3) -> float:
	return volume.sample(p)


func cell_size() -> float:
	return volume.cell_size


func min_chip_radius() -> float:
	return volume.cell_size * ice_config.min_chip_radius_cells


func blocked_message(op: CarveOp, result: IceCarveResult) -> String:
	if result.blocked_points == 0:
		return ""
	var index: int = layer_index_at(op.center.y)
	var layer: PitLayer = config.layers[index]
	if op.center.y < volume.cell_size * 2.0:
		return "That's bedrock. You've reached the bottom of the dig."
	if layer.min_tool_tier <= op.tier:
		return "That's rock or a camp post: it can't be dug."
	var tool: ToolDefinition = ToolCatalog.get_tier(layer.min_tool_tier)
	return "%s is too hard for this tool. You need a %s or better." % [
		layer.display_name, tool.display_name if tool != null else "better tool"]


## Meshes every changed chunk (and its neighbours) and waits for it (load time).
func rebuild_all_now() -> void:
	_wait_for_workers()
	for key: Vector3i in volume.changed_chunks():
		_mark_chunk_and_neighbours(key)
	_dispatch_dirty_chunks()
	var sheet_changed: bool = false
	for coord: Vector3i in _in_flight.keys():
		WorkerThreadPool.wait_for_task_completion(_in_flight[coord])
		sheet_changed = _apply_result(coord) or sheet_changed
	_in_flight.clear()
	if sheet_changed:
		_surface.rebuild()
	ice_changed.emit(AABB(Vector3.ZERO, Vector3(volume.points) * volume.cell_size))


func to_bytes() -> PackedByteArray:
	return PitVolumeCodec.encode(volume)


func load_bytes(data: PackedByteArray) -> bool:
	_wait_for_workers()
	if not PitVolumeCodec.decode(volume, data):
		return false
	rebuild_all_now()
	return true


## Number of chunks waiting for or being meshed.
func pending_rebuilds() -> int:
	return _dirty.size() + _in_flight.size()


func debug_lines() -> PackedStringArray:
	var tris: int = 0
	for chunk: IceChunk in _chunks.values():
		tris += chunk.triangle_count()
	return PackedStringArray([
		"pit grid %s pts, cell %.3f m, chunks %s" % [volume.points, volume.cell_size, volume.chunk_count],
		"changed chunks %d (%.1f MB), meshed %d, flat sheet %d" % [volume.changed_chunks().size(),
			volume.memory_mb(), _chunks.size(), _surface.flat_count()],
		"last carve %.2f ms, last mesh swap %.2f ms, pending %d, triangles %d" % [
			last_carve_ms, last_frame_apply_ms, pending_rebuilds(), tris],
	])


func _process(_delta: float) -> void:
	_apply_finished_chunks(ice_config.max_chunk_applies_per_frame, ice_config.max_apply_ms_per_frame)
	_dispatch_dirty_chunks()


func _exit_tree() -> void:
	_wait_for_workers()


func _mark_dirty(result: IceCarveResult) -> void:
	var c: float = float(volume.chunk_cells)
	var lo: Vector3i = Vector3i(((Vector3(result.min_point) - Vector3.ONE * 2.0) / c).floor())
	var hi: Vector3i = Vector3i(((Vector3(result.max_point) + Vector3.ONE * 2.0) / c).floor())
	lo = lo.max(Vector3i.ZERO)
	hi = hi.min(volume.chunk_count - Vector3i.ONE)
	for z: int in range(lo.z, hi.z + 1):
		for y: int in range(lo.y, hi.y + 1):
			for x: int in range(lo.x, hi.x + 1):
				_dirty[Vector3i(x, y, z)] = true
	ice_changed.emit(result.area)


func _mark_chunk_and_neighbours(key: Vector3i) -> void:
	for dz: int in range(-1, 2):
		for dy: int in range(-1, 2):
			for dx: int in range(-1, 2):
				var n: Vector3i = key + Vector3i(dx, dy, dz)
				if n.x >= 0 and n.y >= 0 and n.z >= 0 and n.x < volume.chunk_count.x \
						and n.y < volume.chunk_count.y and n.z < volume.chunk_count.z:
					_dirty[n] = true


func _dispatch_dirty_chunks() -> void:
	if _dirty.is_empty():
		return
	var ready: Array[Vector3i] = []
	var needed: Dictionary[Vector3i, bool] = {}
	for coord: Vector3i in _dirty.keys():
		if _in_flight.has(coord):
			continue  # still building an older version; rebuild again when it lands
		ready.append(coord)
		for dz: int in range(-1, 2):
			for dy: int in range(-1, 2):
				for dx: int in range(-1, 2):
					needed[coord + Vector3i(dx, dy, dz)] = true
	if ready.is_empty():
		return
	var keys: Array[Vector3i] = []
	keys.assign(needed.keys())
	var snap: PitVolume = volume.snapshot(keys)
	for coord: Vector3i in ready:
		_dirty.erase(coord)
		_in_flight[coord] = WorkerThreadPool.add_task(_build_on_worker.bind(snap, coord))


func _build_on_worker(snap: PitVolume, coord: Vector3i) -> void:
	var c: int = snap.chunk_cells
	var c0: Vector3i = coord * c
	var region: PitRegion = snap.extract(c0 - Vector3i.ONE * 2, c0 + Vector3i.ONE * (c + 2))
	var arrays: Array = []
	var faces: PackedVector3Array = PackedVector3Array()
	var walk: PackedVector3Array = PackedVector3Array()
	var limit: float = PitVolume.CLAMP_CELLS * snap.cell_size
	var n: int = region.values.size()
	# All solid or all air (most neighbours of a change): no surface, skip meshing.
	if region.values.count(-limit) != n and region.values.count(limit) != n:
		var local_c0: Vector3i = c0 - (c0 - Vector3i.ONE * 2).max(Vector3i.ZERO)
		arrays = IceMesher.build_region(region, local_c0, c)
		faces = PackedVector3Array() if arrays.is_empty() else IceMesher.collision_faces(arrays)
		walk = IceMesher.build_walk_region(region, local_c0, c)
	_results_mutex.lock()
	_results[coord] = [arrays, faces, walk]
	_results_mutex.unlock()


func _apply_finished_chunks(max_count: int, max_ms: float) -> void:
	if _in_flight.is_empty():
		return
	var t0: int = Time.get_ticks_usec()
	var applied: int = 0
	var sheet_changed: bool = false
	for coord: Vector3i in _in_flight.keys():
		if applied >= max_count or (Time.get_ticks_usec() - t0) / 1000.0 > max_ms:
			break
		var task: int = _in_flight[coord]
		if not WorkerThreadPool.is_task_completed(task):
			continue
		WorkerThreadPool.wait_for_task_completion(task)
		_in_flight.erase(coord)
		sheet_changed = _apply_result(coord) or sheet_changed
		applied += 1
	if sheet_changed:
		_surface.rebuild()
	if applied > 0:
		last_frame_apply_ms = (Time.get_ticks_usec() - t0) / 1000.0


# Swaps a finished worker result into its chunk node (creating it the first
# time). Returns true if the flat sheet lost a quad and must be rebuilt.
func _apply_result(coord: Vector3i) -> bool:
	_results_mutex.lock()
	var built: Array = _results.get(coord, [[], PackedVector3Array(), PackedVector3Array()])
	_results.erase(coord)
	_results_mutex.unlock()
	var chunk: IceChunk = _chunks.get(coord, null)
	if chunk == null:
		chunk = IceChunk.new()
		chunk.setup(coord, material)
		add_child(chunk)
		_chunks[coord] = chunk
	var arrays: Array = built[0]
	var faces: PackedVector3Array = built[1]
	var walk: PackedVector3Array = built[2]
	chunk.apply_arrays(arrays, faces, walk)
	chunk_rebuilt.emit(coord)
	return _surface.mark_meshed(coord)


func _wait_for_workers() -> void:
	for task: int in _in_flight.values():
		WorkerThreadPool.wait_for_task_completion(task)
	_in_flight.clear()
	_results.clear()
