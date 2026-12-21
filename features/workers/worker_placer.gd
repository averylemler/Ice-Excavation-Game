class_name WorkerPlacer
extends Node
## The local player's right-click: on a bear, asks the level to open the job
## menu for that bear (Avery: "right click on a bear and assign them a role");
## on the pit's ice, once you have bears, asks to mark that spot for a digger
## bear (or take a mark there away, WorkerMarks); on a hopper, asks the level
## to open its rename box. Added to the local player
## by the level. Must NOT change game state.

## The player right-clicked bear `index`.
signal role_menu_requested(index: int)
## The player right-clicked hopper `id`.
signal hopper_rename_requested(id: int)

const REACH: float = 12.0

var _player: PlayerController = null
var _workers: WorkerService = null


## Connects to the player it acts for and the bear workers.
func bind(player: PlayerController, workers: WorkerService) -> void:
	_player = player
	_workers = workers


## Index of the bear the player looks at, or -1.
func aimed_bear() -> int:
	var hit: Dictionary = _aim()
	if hit.is_empty():
		return -1
	var collider: Object = hit["collider"]
	if collider is Node and (collider as Node).has_meta(&"bear_index"):
		var index: int = (collider as Node).get_meta(&"bear_index")
		return index
	return -1


## Id of the hopper the player looks at, or HopperNames.NO_HOPPER.
func aimed_hopper() -> int:
	var hit: Dictionary = _aim()
	var body: Node = hit["collider"] as Node if not hit.is_empty() else null
	var key: String = body.get_meta(&"machine", "") if body != null else ""
	return int(key.trim_prefix("h:")) if key.begins_with("h:") else HopperNames.NO_HOPPER


## The point on the pit's ice the player looks at (world), or Vector3.INF.
func aimed_ice() -> Vector3:
	var hit: Dictionary = _aim()
	var terrain: PitTerrain = _workers.terrain() if _workers != null else null
	if hit.is_empty() or terrain == null:
		return Vector3.INF
	var collider: Object = hit["collider"]
	if collider is Node and terrain.is_ancestor_of(collider as Node):
		var point: Vector3 = hit["position"]
		return point
	return Vector3.INF


func _aim() -> Dictionary:
	var camera: Camera3D = _player.camera
	var from: Vector3 = camera.global_position
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from,
			from - camera.global_basis.z * REACH, PhysicsLayers.INTERACTABLE | PhysicsLayers.WORLD | PhysicsLayers.ICE_WALK)
	query.exclude = [_player.get_rid()]
	return _player.get_world_3d().direct_space_state.intersect_ray(query)


func _unhandled_input(event: InputEvent) -> void:
	if _player == null or not _player.input_enabled or Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		return
	if event.is_action_pressed(InputActions.ASSIGN_ROLE):
		var index: int = aimed_bear()
		if index >= 0:
			role_menu_requested.emit(index)
			get_viewport().set_input_as_handled()
			return
		var hopper_id: int = aimed_hopper()
		if hopper_id != HopperNames.NO_HOPPER:
			hopper_rename_requested.emit(hopper_id)
			get_viewport().set_input_as_handled()
			return
		var point: Vector3 = aimed_ice()
		if point != Vector3.INF and not _workers.bears.is_empty():
			_workers.marks.request_mark(point)
			get_viewport().set_input_as_handled()
