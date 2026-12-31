class_name FindModels
## Display copies of find models (no gameplay parts) and their visible size,
## for the museum, the chamber's giant find and tests. Was part of the old
## find board (FindBoard), which the walk-in museum replaced (2026-12-09).
## Pure helpers: no state, no game logic.


## A display copy of a find's model (no gameplay parts), scaled to fit in a
## cube of `fit` metres (0 = full size), centred on its own origin.
static func display_model(def: SpecimenDefinition, fit: float) -> Node3D:
	var model: Node3D = def.scene.instantiate() as Node3D
	model.set_script(null)  # just the looks, not a Specimen
	SpecimenSurface.apply(model)
	if fit > 0.0:
		model.scale = Vector3.ONE * fit_scale(model, fit)
	return model


## Length (x), height and depth (m) of a find at full size: its model's, or
## its ice block's while it has no model.
static func real_size(def: SpecimenDefinition) -> Vector3:
	if def.scene == null:
		return def.block_size
	var model: Node3D = display_model(def, 0.0)
	var size: Vector3 = visual_bounds(model).size
	model.free()
	return size


## Scale that makes the model's visible size fit in a cube of `fit` metres.
static func fit_scale(model: Node3D, fit: float) -> float:
	var size: Vector3 = visual_bounds(model).size / maxf(model.scale.x, 0.0001)
	return fit / maxf(size.x, maxf(size.y, maxf(size.z, 0.01)))


## Puts `model` (a child of something) so its visible bottom centre is at
## `base` in the parent's space.
static func stand_on(model: Node3D, base: Vector3) -> void:
	var bounds: AABB = visual_bounds(model)
	model.position += base - Vector3(bounds.get_center().x, bounds.position.y, bounds.get_center().z)


## Box around a model's visible meshes (hidden gameplay stand-ins skipped), in
## the model's parent space (with the model's own scale and rotation).
static func visual_bounds(model: Node3D) -> AABB:
	var box: AABB = AABB()
	var first: bool = true
	var stack: Array[Dictionary] = [{"node": model, "xf": model.transform}]
	while not stack.is_empty():
		var item: Dictionary = stack.pop_back()
		var node: Node = item["node"]
		var xf: Transform3D = item["xf"]
		if node is Node3D and not (node as Node3D).visible:
			continue
		if node is MeshInstance3D and (node as MeshInstance3D).mesh != null:
			var b: AABB = xf * (node as MeshInstance3D).mesh.get_aabb()
			box = b if first else box.merge(b)
			first = false
		for child: Node in node.get_children():
			if child is Node3D:
				stack.append({"node": child, "xf": xf * (child as Node3D).transform})
	return box
