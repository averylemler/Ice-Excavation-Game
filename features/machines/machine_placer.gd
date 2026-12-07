class_name MachinePlacer
extends Node
## The local player's "build" keys in the open pit: L stands a ladder where
## you are (facing the wall you look at), C puts the ice compactor in front of
## you. Added to the local player by the pit level. Only calls
## MachineService.request_*. Must NOT change game state.

const COMPACTOR_DISTANCE: float = 1.2

var _service: MachineService = null
var _player: PlayerController = null


## Connects to the service and the player it acts for.
func bind(service: MachineService, player: PlayerController) -> void:
	_service = service
	_player = player


func _unhandled_input(event: InputEvent) -> void:
	if _player == null or not _player.input_enabled or Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		return
	var yaw: float = _player.global_rotation.y
	if event.is_action_pressed(InputActions.PLACE_LADDER):
		_service.request_place_ladder(_player.global_position, yaw)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed(InputActions.PLACE_MACHINE):
		var forward: Vector3 = -_player.global_basis.z
		_service.request_place_compactor(_player.global_position + forward * COMPACTOR_DISTANCE, yaw)
		get_viewport().set_input_as_handled()
