class_name BlueprintGhost
extends Node3D
## The see-through outline that follows your mouse while you place something:
## the thing's own model (BlueprintKind.model) in blueprint blue, red where
## it can't go. Owned by BlueprintPlacer. Looks only.
## Must NOT change game state.

## A model is made again when its length changed by more than this (m).
const REMAKE: float = 0.1

var _model: Node3D = null
var _kind: StringName = &""
var _reach: Vector3 = Vector3.INF


func _ready() -> void:
	top_level = true
	visible = false


## Shows `kind`'s outline from `a` to `b` facing `yaw`, red unless `fits`.
func show_kind(kind: BlueprintKind, a: Vector3, b: Vector3, yaw: float, fits: bool) -> void:
	# In its own space, so turning a bridge does not count as a new length.
	var reach: Vector3 = (b - a).rotated(Vector3.UP, -yaw)
	if _model == null or _kind != kind.id or not reach.is_equal_approx(_reach) and reach.distance_to(_reach) > REMAKE:
		if _model != null:
			_model.queue_free()
		_model = kind.model.call(a, b) as Node3D
		add_child(_model)
		BlueprintLook.make_ghost(_model)
		_kind = kind.id
		_reach = reach
	visible = true
	global_transform = Transform3D(Basis(Vector3.UP, yaw), a)
	BlueprintLook.set_tint(_model, BlueprintLook.GHOST_TINT if fits else BlueprintLook.BAD_TINT)


## Hides the outline.
func clear() -> void:
	visible = false
