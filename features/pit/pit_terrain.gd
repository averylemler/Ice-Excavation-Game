class_name PitTerrain
extends PitMeshes
## The open pit in the world: everything that reads or changes its ice goes
## through here (digging, sawing, hollowing out finds, saving). Turning the
## changed ice into meshes and showing them is the PitMeshes half. Its local
## space is pit space; finds (Specimen nodes) are its children.
## Must NOT decide who may carve (IceService) or know about money.

## How long the last chip took to cut (debug overlay).
var last_carve_ms: float = 0.0


## Makes a fresh, untouched pit. Finds are hollowed out afterwards by the level.
func build() -> void:
	assert(config != null and ice_config != null, "PitTerrain needs a PitConfig and an IceConfig")
	_clear_meshes()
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
		volume.add_shape(mound.grow(PitMounds.BLEND), PitMounds.distance_to(sy, mound))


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
## `half` = half the size of a box around `center` that holds the shape.
func subtract_shape(center: Vector3, half: Vector3, shape_distance: Callable) -> IceCarveResult:
	var result: IceCarveResult = volume.subtract_shape(center, half, shape_distance)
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


## Overrides IceTerrain.debug_lines().
func debug_lines() -> PackedStringArray:
	return PackedStringArray([
		"pit grid %s pts, cell %.3f m, chunks %s" % [volume.points, volume.cell_size, volume.chunk_count],
		"last carve %.2f ms" % last_carve_ms,
		"smooth digging: blend x%.2f, fin passes %d" % [ice_config.carve_blend_ratio,
			ice_config.carve_smooth_passes],
	]) + _mesh_debug_lines() + dug_map.debug_lines() + air_map.debug_lines()


## Changes how smooth newly dug ice is, for this session (cheat ice_smooth).
func set_smoothing(blend_ratio: float, chip_passes: int) -> void:
	ice_config.carve_blend_ratio = blend_ratio
	ice_config.carve_smooth_passes = chip_passes
