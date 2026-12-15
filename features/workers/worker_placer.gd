class_name WorkerPlacer
extends Node
## The local player's right-click on a bear: asks the level to open the job
## menu for that bear (Avery: "right click on a bear and assign them a role").
## Added to the local player by the level. Must NOT change game state.

## The player right-clicked bear `index`.
signal role_menu_requested(index: int)

const REACH: float = 12.0

var _player: PlayerController = null


## Connects to the player it acts for.
func bind(player: PlayerController) -> void:
	_player = player


## Index of the bear the player looks at, or -1.
func aimed_bear() -> int:
	var camera: Camera3D = _player.camera
	var from: Vector3 = camera.global_position
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from,
			from - camera.global_basis.z * REACH, PhysicsLayers.INTERACTABLE | PhysicsLayers.WORLD | PhysicsLayers.ICE_WALK)
	query.exclude = [_player.get_rid()]
	var hit: Dictionary = _player.get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return -1
	var collider: Object = hit["collider"]
	if collider is Node and (collider as Node).has_meta(&"bear_index"):
		var index: int = (collider as Node).get_meta(&"bear_index")
		return index
	return -1


func _unhandled_input(event: InputEvent) -> void:
	if _player == null or not _player.input_enabled or Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		return
	if event.is_action_pressed(InputActions.ASSIGN_ROLE):
		var index: int = aimed_bear()
		if index >= 0:
			role_menu_requested.emit(index)
			get_viewport().set_input_as_handled()
