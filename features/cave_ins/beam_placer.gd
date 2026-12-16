class_name BeamPlacer
extends Node
## The local player's support beam (picked in the B build menu): asks to stand a support beam where they stand
## (CaveInService checks the upgrade, the count and the roof). Added to the
## local player by the level. Must NOT change game state.

var _service: CaveInService = null
var _player: PlayerController = null


## Connects to the service and the player it acts for.
func bind(service: CaveInService, player: PlayerController) -> void:
	_service = service
	_player = player


func _unhandled_input(event: InputEvent) -> void:
	if _player == null or not _player.input_enabled or Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		return
	if event.is_action_pressed(InputActions.PLACE_BEAM):
		_service.request_place_beam(_player.global_position)
		get_viewport().set_input_as_handled()
