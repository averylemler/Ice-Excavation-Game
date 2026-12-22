class_name AutomationPreview
extends Node3D
## What the placer shows while you build: a see-through outline of the
## machine where you look (red where it can't go), a glowing post where a
## belt will start, and a see-through belt with sliding arrows from the
## last bend to where you look (red if it can't go there), pointing the way
## the ice will ride. Owned by AutomationPlacer. Looks only.
## Must NOT change game state.

var _ghosts: Dictionary[StringName, Node3D] = {}
var _model_of: Callable = Callable()  # (kind: StringName) -> Node3D
var _belt: Node3D = null
var _strip: MeshInstance3D = null
var _arrows: BeltArrows = null
var _start: Node3D = null


## Builds the belt preview and start post (ice rides the arrows at `speed`);
## `model_of` (kind -> Node3D) makes a machine's model.
func setup(speed: float, model_of: Callable) -> void:
	_model_of = model_of
	top_level = true
	_belt = AutomationModels.belt_preview(speed)
	add_child(_belt)
	_strip = _belt.get_node("Strip") as MeshInstance3D
	_arrows = _belt.get_node("Arrows") as BeltArrows
	_start = AutomationModels.belt_start_marker()
	add_child(_start)
	hide_all()


## Hides everything.
func hide_all() -> void:
	for ghost: Node3D in _ghosts.values():
		ghost.visible = false
	if _belt != null:
		_belt.visible = false
		_start.visible = false


## The see-through belt (tests): visible while a belt is being laid.
func belt() -> Node3D:
	return _belt


## Shows machine `kind`'s outline at `at` facing `yaw`, red unless `fits`.
func show_machine(kind: StringName, at: Vector3, yaw: float, fits: bool) -> void:
	hide_all()
	var ghost: Node3D = _ghost(kind)
	ghost.visible = true
	ghost.global_transform = Transform3D(Basis(Vector3.UP, yaw), at)
	BlueprintLook.set_tint(ghost, BlueprintLook.GHOST_TINT if fits else BlueprintLook.BAD_TINT)


## Shows the post where a belt will start.
func show_start(at: Vector3) -> void:
	hide_all()
	_start.visible = true
	_start.global_position = at


## Shows the see-through belt from `a` to `b`, red unless `fits`.
func show_belt(a: Vector3, b: Vector3, fits: bool) -> void:
	hide_all()
	_start.visible = true
	_start.global_position = a
	var flat: Vector3 = Vector3(b.x - a.x, 0.0, b.z - a.z)
	var length: float = flat.length()
	if length < 0.05:
		return
	_belt.visible = true
	_belt.global_transform = Transform3D(Basis.looking_at(flat / length, Vector3.UP), a + Vector3.UP * AutomationModels.BELT_HEIGHT)
	_strip.scale = Vector3(1.0, 1.0, length)
	_strip.position = Vector3(0.0, 0.0, -length * 0.5)
	_arrows.set_length(length)
	_strip.material_override = AutomationModels.material("ghost" if fits else "ghost_bad")


func _ghost(kind: StringName) -> Node3D:
	if _ghosts.has(kind):
		return _ghosts[kind]
	var model: Node3D = _model_of.call(kind) as Node3D
	add_child(model)
	BlueprintLook.make_ghost(model)
	_ghosts[kind] = model
	return model
