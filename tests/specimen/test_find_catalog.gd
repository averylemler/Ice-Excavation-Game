extends TestCase
## The catalog of finds (data/specimens/): every find is complete, fits in
## the space the pit gives it, and is buried in at least one layer or mound.

const CONFIG: PitConfig = preload("res://data/pit/pit_config.tres")


func _all() -> Array[SpecimenDefinition]:
	var list: Array[SpecimenDefinition] = []
	for res: Resource in ResourceCatalog.load_all("res://data/specimens"):
		list.append(res as SpecimenDefinition)
	return list


func test_every_find_is_complete_and_fits_its_box() -> void:
	var ids: Dictionary[StringName, bool] = {}
	for def: SpecimenDefinition in _all():
		check(def.id != &"" and not ids.has(def.id), "%s: unique id" % def.id)
		ids[def.id] = true
		check(def.display_name != "" and def.description != "", "%s: name and description" % def.id)
		check(def.scene != null, "%s: has a model" % def.id)
		if def.scene == null:
			continue
		if def.is_final:
			continue  # final finds get their own chamber, not a layer box
		var model: Node3D = FindModels.display_model(def, 0.0)
		var bounds: AABB = FindModels.visual_bounds(model)
		model.free()
		# The pit places the model's origin at position_in_block inside a box of
		# block_size x find_box_scale; a little overhang is fine (the hollow
		# follows the model), more means it pokes into the next find's space.
		var room: Vector3 = def.block_size * CONFIG.find_box_scale
		var lo: Vector3 = -room * def.position_in_block - Vector3.ONE * 0.1
		var hi: Vector3 = room * (Vector3.ONE - def.position_in_block) + Vector3.ONE * 0.1
		check(bounds.position.x >= lo.x and bounds.position.y >= lo.y and bounds.position.z >= lo.z
				and bounds.end.x <= hi.x and bounds.end.y <= hi.y and bounds.end.z <= hi.z,
				"%s: model %s fits its space %s" % [def.id, bounds, AABB(lo, hi - lo)])
	check(ids.size() >= 30, "at least 30 kinds of find (%d)" % ids.size())


func test_every_find_can_be_buried() -> void:
	var placed: Dictionary[StringName, bool] = {}
	for layer: PitLayer in CONFIG.layers:
		for def: SpecimenDefinition in layer.find_pool:
			placed[def.id] = true
			var room_y: float = def.block_size.y * CONFIG.find_box_scale + CONFIG.find_gap * 2.0
			check(room_y < layer.thickness, "%s fits in %s with its gaps" % [def.id, layer.display_name])
	for def: SpecimenDefinition in CONFIG.mound_find_pool:
		placed[def.id] = true
	for def: SpecimenDefinition in _all():
		if def.is_final:
			# Giant final finds sit in their own chamber at the bottom, never in a layer.
			check(not placed.has(def.id), "%s (final find) is not in a layer or mound pool" % def.id)
		else:
			check(placed.has(def.id), "%s is in a layer or mound pool" % def.id)
