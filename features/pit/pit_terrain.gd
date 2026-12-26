class_name PitTerrain
extends IceTerrain
## The open pit in the world: owns the PitVolume (data), one IceChunk node per
## chunk that was ever dug near (meshed on worker threads), and the two
## PitSurface sheets that draw all untouched flat ice cheaply (the top, and
## the underside seen from the chamber). Its local space is pit
## space; finds (Specimen nodes) are its children.
## Must NOT decide who may carve (IceService) or know about money.

## Emitted on every peer after the ice changed (carve, load, new pit).
signal ice_changed(area: AABB)

@export var config: PitConfig
## Loose-piece and mesh-swap limits (shared ice settings).
@export var ice_config: IceConfig
@export var material: Material

var volume: PitVolume = PitVolume.new()
## Where the ice has been dug, for the ice shader (see PitDugMap).
var dug_map: PitDugMap = PitDugMap.new()
## Which chunks can be seen from the camera (sealed pockets are not drawn).
var air_map: PitAirMap = PitAirMap.new()
## Pit-space point to mesh around first after a new pit or a load (the local
## player; set by the level). Vector3.INF = the camp.
var mesh_focus: Vector3 = Vector3.INF
## Debug numbers shown on the overlay.
var last_carve_ms: float = 0.0
var last_frame_apply_ms: float = 0.0

var _surface: PitSurface = PitSurface.new()
var _underside: PitSurface = PitSurface.new()
var _top_dirty: bool = false
var _bottom_dirty: bool = false
var _chunks: Dictionary[Vector3i, IceChunk] = {}
var _queue: PitMeshQueue = PitMeshQueue.new()
## Finished chunks not swapped in yet because a frame ran out of time.
var _finished: Array[Vector3i] = []
var _drawn_dirty: bool = false
## Debug: triangles, buried chunks, buried triangles, counted at _counted_msec.
var _counts: Vector3i = Vector3i.ZERO
var _counted_msec: int = -100000


func _ready() -> void:
	add_child(_surface)
	_underside.make_bottom()
	add_child(_underside)
	dug_map.name = "DugMap"
	add_child(dug_map)
	air_map.name = "AirMap"
	add_child(air_map)
	air_map.drawn_changed.connect(func() -> void: _drawn_dirty = true)


## Makes a fresh, untouched pit. Finds are hollowed out afterwards by the level.
func build() -> void:
	assert(config != null and ice_config != null, "PitTerrain needs a PitConfig and an IceConfig")
	_queue.clear()
	_finished.clear()
	for chunk: IceChunk in _chunks.values():
		remove_child(chunk)
		chunk.queue_free()
	_chunks.clear()
	volume = PitVolume.new()
	volume.setup(config)
	_surface.setup(volume, material)
	_underside.setup(volume, material)
	# The shader dims sun and sky light below the original ice top.
	var mat: ShaderMaterial = material as ShaderMaterial
	if mat != null:
		mat.set_shader_parameter(&"top_y", volume.surface_y)
	dug_map.bind(self)
	air_map.bind(self)


## Raises the mounds of ice on the surface (PitMounds), when a pit is made.
## Meshed with everything else by rebuild_soon().
func add_mounds(mounds: Array[AABB]) -> void:
	volume.rules.mounds = mounds
	var sy: float = volume.surface_y
	for mound: AABB in mounds:
		volume.add_shape(mound.grow(PitMounds.BLEND), func(p: Vector3) -> float:
			return PitMounds.mound_distance(p, sy, mound))


## Fills a shape with ice during play (a cave-in's rubble) and remeshes it
## soon. `box` (pit space) must hold the whole shape. Same result on every PC.
func fill_shape(box: AABB, shape_distance: Callable) -> void:
	volume.add_shape(box, shape_distance)
	var result: IceCarveResult = IceCarveResult.new()
	result.min_point = Vector3i((box.position / volume.cell_size).floor())
	result.max_point = Vector3i((box.end / volume.cell_size).ceil())
	result.area = box
	_mark_dirty(result)


## Ice within these pit-space boxes can be cut by any tool (around finds).
func set_soft_boxes(boxes: Array[AABB]) -> void:
	volume.rules.soft_boxes = boxes


## Ice within these pit-space boxes is never cut by an Ice Robot (around finds).
func set_shell_boxes(boxes: Array[AABB]) -> void:
	volume.rules.shell_boxes = boxes


## Pit-space height of the original surface.
func surface_y() -> float:
	return volume.surface_y


## Index of the layer at a pit-space height.
func layer_index_at(y: float) -> int:
	return volume.rules.layer_index_at(y)


## Highest ice point below `top` in the column at pit-space (x, z), or -1 if
## the column is dug through to the chamber. Same answer on every PC (reads the data).
func floor_height(x: float, z: float, top: float) -> float:
	var h: float = volume.cell_size
	var y: float = minf(top, volume.surface_y)
	while y > 0.0:
		if volume.sample(Vector3(x, y, z)) < 0.0:
			return y
		y -= h
	return -1.0


## Overrides IceTerrain.carve().
func carve(op: CarveOp) -> IceCarveResult:
	var t0: int = Time.get_ticks_usec()
	var result: IceCarveResult = volume.carve(op, ice_config.loose_piece_max_litres, ice_config.loose_search_margin_cells)
	last_carve_ms = (Time.get_ticks_usec() - t0) / 1000.0
	_mark_dirty(result)
	return result


## Saws a line into the pit (every PC, same result): cuts each groove with a
## tool of `tier`, then takes out the pieces it set free (PitBlockFinder)
## and scraps up to `sliver_cells` thick beside the grooves.
## Returns {"cut": IceCarveResult (the grooves, area = everything changed),
## "pieces": Array[Dictionary] (pit space), "slivers": Vector2(litres, value)}.
func saw_line(slots: Array[SawSlot], into: Vector3, bottom: float, tier: int, margin: float,
		max_litres: float, sliver_cells: int = 0) -> Dictionary:
	var t0: int = Time.get_ticks_usec()
	var cut: IceCarveResult = IceCarveResult.new()
	var area: AABB = slots[0].bounds()
	for slot: SawSlot in slots:
		var r: IceCarveResult = volume.cut_shape(slot.bounds().grow(volume.cell_size), slot.distance, tier)
		cut.litres += r.litres
		cut.value_litres += r.value_litres
		cut.blocked_points += r.blocked_points
		area = area.merge(r.area)
		_mark_dirty(r)
	var found: Dictionary = PitBlockFinder.take(volume, slots, into, bottom, margin, tier, max_litres, sliver_cells)
	var taken: IceCarveResult = found["result"]
	_mark_dirty(taken)
	cut.area = area.merge(taken.area) if not (found["pieces"] as Array).is_empty() else area
	last_carve_ms = (Time.get_ticks_usec() - t0) / 1000.0
	return {"cut": cut, "pieces": found["pieces"], "slivers": found["slivers"]}


## Hollows a find out when a pit is made. Not meshed right away: the level
## calls rebuild_soon() once every find is in (IceService.reset_counters).
func subtract_shape(center: Vector3, reach: float, shape_distance: Callable) -> IceCarveResult:
	var result: IceCarveResult = volume.subtract_shape(center, reach, shape_distance)
	dug_map.mark_initial(result.area)  # made with the pit: not "dug" ice
	ice_changed.emit(result.area)
	return result


## Overrides IceTerrain.sample().
func sample(p: Vector3) -> float:
	return volume.sample(p)


## Overrides IceTerrain.cell_size().
func cell_size() -> float:
	return volume.cell_size


## Overrides IceTerrain.min_chip_radius().
func min_chip_radius() -> float:
	return volume.cell_size * ice_config.min_chip_radius_cells


## Overrides IceTerrain.hardness_at().
func hardness_at(p: Vector3) -> float:
	return config.layers[layer_index_at(p.y)].hardness


## Overrides IceTerrain.chip_blend().
func chip_blend(radius: float) -> float:
	return radius * ice_config.carve_blend_ratio


## Overrides IceTerrain.chip_smooth_passes().
func chip_smooth_passes() -> int:
	return ice_config.carve_smooth_passes


## Overrides IceTerrain.blocked_message().
func blocked_message(op: CarveOp, result: IceCarveResult) -> String:
	if result.blocked_points == 0:
		return ""
	# A beam is blocked at the face it hit, so name that layer (not the beam's far end).
	var index: int = layer_index_at(op.entry_point().y)
	var layer: PitLayer = config.layers[index]
	if layer.min_tool_tier <= op.tier:
		return "That's rock or a camp post: it can't be dug."
	var tool: ToolDefinition = ToolCatalog.get_tier(layer.min_tool_tier)
	return "%s is too hard for this tool. You need a %s or better." % [
		layer.display_name, tool.display_name if tool != null else "better tool"]


## Meshes every changed chunk (and its neighbours) and waits for it (tests,
## cheats). The game itself uses rebuild_soon(), which doesn't stall.
func rebuild_all_now() -> void:
	_queue.clear()
	_finished.clear()
	var all: Array[Vector3i] = []
	all.assign(_changed_and_neighbours().keys())
	_queue.mark_background(all)
	air_map.mark_all_changed()
	_queue.dispatch(volume, true)
	var sheet_changed: bool = false
	for coord: Vector3i in _queue.wait_all():
		sheet_changed = _apply_result(coord) or sheet_changed
	if sheet_changed:
		_rebuild_sheets()
	ice_changed.emit(AABB(Vector3.ZERO, Vector3(volume.points) * volume.cell_size))


## Meshes every changed chunk (and its neighbours) a few at a time in the
## background, nearest to mesh_focus first. A new or loaded pit is playable at
## once; buried finds far away get their ice a few seconds later.
func rebuild_soon() -> void:
	var focus: Vector3 = mesh_focus if mesh_focus != Vector3.INF \
			else Vector3(config.camp_center.x, volume.surface_y, config.camp_center.y)
	var c: float = volume.chunk_cells * volume.cell_size
	var keys: Array[Vector3i] = []
	keys.assign(_changed_and_neighbours().keys())
	keys.sort_custom(func(a: Vector3i, b: Vector3i) -> bool:
		return (Vector3(a) * c).distance_squared_to(focus) < (Vector3(b) * c).distance_squared_to(focus))
	_queue.mark_background(keys)
	air_map.mark_all_changed()
	ice_changed.emit(AABB(Vector3.ZERO, Vector3(volume.points) * volume.cell_size))


## Overrides IceTerrain.to_bytes().
func to_bytes() -> PackedByteArray:
	return PitVolumeCodec.encode(volume)


## Overrides IceTerrain.load_bytes().
func load_bytes(data: PackedByteArray) -> bool:
	_queue.clear()
	_finished.clear()
	if not PitVolumeCodec.decode(volume, data):
		return false
	rebuild_soon()
	return true


## Coords of every chunk that has a node (was meshed with a surface once).
func meshed_chunks() -> Array[Vector3i]:
	return _chunks.keys()


## Number of chunks waiting for or being meshed.
func pending_rebuilds() -> int:
	return _queue.pending() + _finished.size()


## Overrides IceTerrain.debug_lines().
func debug_lines() -> PackedStringArray:
	# Counting every chunk took about 5 ms: at most once a second (B-033).
	if Time.get_ticks_msec() - _counted_msec > 1000:
		_counted_msec = Time.get_ticks_msec()
		_counts = Vector3i.ZERO
		for chunk: IceChunk in _chunks.values():
			_counts.x += chunk.triangle_count()
			if chunk.is_distance_limited():
				_counts.y += 1
				_counts.z += chunk.triangle_count()
	var tris: int = _counts.x
	var buried: int = _counts.y
	var buried_tris: int = _counts.z
	return PackedStringArray([
		"pit grid %s pts, cell %.3f m, chunks %s" % [volume.points, volume.cell_size, volume.chunk_count],
		"changed chunks %d (%.1f MB), meshed %d, flat sheets %d + %d" % [volume.changed_chunks().size(),
			volume.memory_mb(), _chunks.size(), _surface.flat_count(), _underside.flat_count()],
		"last carve %.2f ms, last mesh swap %.2f ms, pending %d, triangles %d" % [
			last_carve_ms, last_frame_apply_ms, pending_rebuilds(), tris],
		"smooth digging: blend x%.2f, fin passes %d" % [ice_config.carve_blend_ratio,
			ice_config.carve_smooth_passes],
		"buried hollows (drawn within %.0f m only): %d chunks, %d triangles" % [
			config.buried_ice_draw_distance, buried, buried_tris],
	]) + dug_map.debug_lines() + air_map.debug_lines()


## Changes how smooth newly dug ice is, for this session (cheat ice_smooth).
func set_smoothing(blend_ratio: float, chip_passes: int) -> void:
	ice_config.carve_blend_ratio = blend_ratio
	ice_config.carve_smooth_passes = chip_passes


func _process(delta: float) -> void:
	_apply_finished_chunks(ice_config.max_chunk_applies_per_frame, ice_config.max_apply_ms_per_frame)
	_queue.dispatch(volume)
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam != null:
		air_map.update(to_local(cam.global_position), delta)
	if _drawn_dirty:
		_apply_drawn()


func _exit_tree() -> void:
	_queue.clear()


func _mark_dirty(result: IceCarveResult) -> void:
	if result.max_point.x < result.min_point.x:
		return  # nothing changed (ice too hard for the tool, or only air)
	var c: float = float(volume.chunk_cells)
	var lo: Vector3i = Vector3i(((Vector3(result.min_point) - Vector3.ONE * 2.0) / c).floor())
	var hi: Vector3i = Vector3i(((Vector3(result.max_point) + Vector3.ONE * 2.0) / c).floor())
	lo = lo.max(Vector3i.ZERO)
	hi = hi.min(volume.chunk_count - Vector3i.ONE)
	for z: int in range(lo.z, hi.z + 1):
		for y: int in range(lo.y, hi.y + 1):
			for x: int in range(lo.x, hi.x + 1):
				var coord: Vector3i = Vector3i(x, y, z)
				_queue.mark(coord)
				air_map.mark_changed(coord)
				if _chunks.has(coord):
					_chunks[coord].set_drawn(true)
	ice_changed.emit(result.area)


# Every changed chunk and the chunks around it (they share its surface),
# plus the surface chunks along the round rim (the flat sheet can't draw it).
func _changed_and_neighbours() -> Dictionary[Vector3i, bool]:
	var out: Dictionary[Vector3i, bool] = {}
	for key: Vector3i in volume.rim_chunks():
		out[key] = true
	for key: Vector3i in volume.changed_chunks():
		for dz: int in range(-1, 2):
			for dy: int in range(-1, 2):
				for dx: int in range(-1, 2):
					var n: Vector3i = key + Vector3i(dx, dy, dz)
					if n.x >= 0 and n.y >= 0 and n.z >= 0 and n.x < volume.chunk_count.x \
							and n.y < volume.chunk_count.y and n.z < volume.chunk_count.z:
						out[n] = true
	return out


func _apply_finished_chunks(max_count: int, max_ms: float) -> void:
	var t0: int = Time.get_ticks_usec()
	var applied: int = 0
	var sheet_changed: bool = false
	# Leftovers from last frame first (they used to be dropped: BUGS B-022).
	_finished.append_array(_queue.finished(maxi(0, max_count - _finished.size())))
	while applied < _finished.size() and applied < max_count:
		var coord: Vector3i = _finished[applied]
		applied += 1
		if _queue.has_result(coord):  # (a rebuild of it may have landed already)
			sheet_changed = _apply_result(coord) or sheet_changed
		if (Time.get_ticks_usec() - t0) / 1000.0 > max_ms:
			break
	_finished = _finished.slice(applied)
	if sheet_changed:
		_rebuild_sheets()
	if applied > 0:
		last_frame_apply_ms = (Time.get_ticks_usec() - t0) / 1000.0


# Swaps a finished worker result into its chunk node (creating it the first
# time it has a surface). Returns true if the flat sheet lost a quad.
func _apply_result(coord: Vector3i) -> bool:
	var built: Array = _queue.take_result(coord)
	var arrays: Array = built[0]
	var faces: PackedVector3Array = built[1]
	var walk: PackedVector3Array = built[2]
	var buried: bool = built[3]
	var chunk: IceChunk = _chunks.get(coord, null)
	if chunk == null and not arrays.is_empty():
		chunk = IceChunk.new()
		chunk.setup(coord, material)
		add_child(chunk)
		_chunks[coord] = chunk
	if chunk != null:
		chunk.apply_arrays(arrays, faces, walk)
		chunk.set_draw_distance(config.buried_ice_draw_distance if buried else 0.0)
		chunk.set_drawn(air_map.is_drawn(coord))
	chunk_rebuilt.emit(coord)
	_top_dirty = _surface.mark_meshed(coord) or _top_dirty
	_bottom_dirty = _underside.mark_meshed(coord) or _bottom_dirty
	return _top_dirty or _bottom_dirty


# Rebuilds the sheets that lost a quad.
func _rebuild_sheets() -> void:
	if _top_dirty:
		_surface.rebuild()
	if _bottom_dirty:
		_underside.rebuild()
	_top_dirty = false
	_bottom_dirty = false


# Shows only the chunks the camera can see (PitAirMap; BUGS B-033).
func _apply_drawn() -> void:
	var t0: int = Time.get_ticks_usec()
	_drawn_dirty = false
	var hidden: int = 0
	for coord: Vector3i in _chunks:
		var on: bool = air_map.is_drawn(coord)
		_chunks[coord].set_drawn(on)
		if not on:
			hidden += 1
	air_map.set_hidden_count(hidden, (Time.get_ticks_usec() - t0) / 1000.0)
