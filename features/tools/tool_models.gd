class_name ToolModels
## The first-person model of each tool, built in code with MeshForge
## (hand_tool_models.gd, power_tool_models.gd, heat_tool_models.gd). Every
## model is held at the origin with the working end up (+Y) and its front (the
## spike, the trigger) toward -X; ToolView turns it into the hand.
## Each model is one mesh, made once and kept. Purely cosmetic.

const MAKERS: Array[GDScript] = [
	preload("res://features/tools/hand_tool_models.gd"),
	preload("res://features/tools/power_tool_models.gd"),
	preload("res://features/tools/heat_tool_models.gd"),
]


## Returns a new node holding the model for `model_id` (the ice pick if unknown).
static func build(model_id: StringName) -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = "Model_%s" % model_id
	var view: MeshInstance3D = MeshForge.show(root, _mesh_of(model_id))
	view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return root


## Whether `model_id` has its own model (tests).
static func has_model(model_id: StringName) -> bool:
	return MAKERS.any(func(maker: GDScript) -> bool: return (maker.call(&"ids") as Array).has(model_id))


static func _mesh_of(model_id: StringName) -> ArrayMesh:
	var id: StringName = model_id if has_model(model_id) else &"ice_pick"
	return MeshForge.kept("tool_%s" % id, MeshForge.TOOL, func(f: MeshForge) -> void:
		for maker: GDScript in MAKERS:
			if (maker.call(&"ids") as Array).has(id):
				maker.call(&"make", id, f))
