class_name Interactor
extends RayCast3D
## Looks for an Interactable in front of the camera, reports the prompt text,
## and calls interact() when the player presses E. Must NOT know what any
## interactable does.

## Emitted when the thing under the crosshair changes ("" = nothing).
signal prompt_changed(text: String)

var _current: Interactable = null
var _active: bool = false


func _ready() -> void:
	collision_mask = PhysicsLayers.INTERACTABLE
	enabled = false


## Turns looking/interacting on or off (off for remote players and in menus).
func set_active(on: bool) -> void:
	_active = on
	enabled = on
	if not on:
		_set_current(null)


## Sets how far the player can reach.
func set_reach(metres: float) -> void:
	target_position = Vector3(0.0, 0.0, -metres)


func _physics_process(_delta: float) -> void:
	if not _active:
		return
	_set_current(get_collider() as Interactable if is_colliding() else null)


func _unhandled_input(event: InputEvent) -> void:
	if _active and _current != null and event.is_action_pressed(InputActions.INTERACT):
		_current.interact()
		get_viewport().set_input_as_handled()


func _set_current(target: Interactable) -> void:
	if target == _current and (_current == null or is_instance_valid(_current)):
		return  # (a freed target, e.g. an ice block that was cut, compares equal to null: BUGS B-028)
	_current = target
	prompt_changed.emit(target.prompt if target != null else "")
