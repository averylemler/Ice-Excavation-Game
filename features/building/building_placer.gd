class_name BuildingPlacer
extends Node
## The local player's builder: the build menu's Lamppost, Hole cover, Bridge
## and Decor cards call place(id). It builds the piece where you look (a
## bridge: from the deck edge you face, out to the rim), or takes down the
## piece of that kind you are looking at. Stays in the level (PitSiteBuilding) and is
## bound to each new local player.
## Must NOT change game state (only calls request_*).

## Emitted with a hint for the HUD.
signal message(text: String)

var _service: BuildingService = null
var _player: PlayerController = null


## Connects to the service and the player it acts for.
func bind(service: BuildingService, player: PlayerController) -> void:
	_service = service
	_player = player


## Builds piece `id` where the player looks, or takes down the one in view.
func place(id: StringName) -> void:
	var def: BuildPiece = _service.piece(id)
	if def == null or not is_instance_valid(_player):
		return
	var yaw: float = _player.camera.global_rotation.y + PI  # facing away from the camera = where you look
	if def.kind == BuildPiece.Kind.BRIDGE:
		var looked: Dictionary = aim()
		var index: int = _index_of(looked)
		if index >= 0 and BuildingService.id_of(_service.pieces[index]) == id:
			_service.request_remove(index)
		else:
			_service.request_place(id, _player.global_position, yaw)
		return
	var hit: Dictionary = aim()
	if hit.is_empty():
		message.emit("Look at the ground where the %s should go." % def.title.to_lower())
		return
	var at: int = _index_of(hit)
	if at >= 0 and BuildingService.id_of(_service.pieces[at]) == id:
		_service.request_remove(at)
		return
	var spot: Vector3 = hit["pos"]
	_service.request_place(id, spot, yaw)


## Where the player looks (world) and what is there: {"pos", "collider"}, or
## {} if nothing is within reach.
func aim() -> Dictionary:
	var camera: Camera3D = _player.camera
	var from: Vector3 = camera.global_position
	var to: Vector3 = from - camera.global_basis.z * _service.config.reach
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from, to,
			PhysicsLayers.WORLD | PhysicsLayers.ICE | PhysicsLayers.ICE_WALK | PhysicsLayers.INTERACTABLE)
	query.exclude = [_player.get_rid()]
	var hit: Dictionary = _player.get_world_3d().direct_space_state.intersect_ray(query)
	return {} if hit.is_empty() else {"pos": hit["position"], "collider": hit["collider"]}


# The built piece a hit landed on, or -1.
func _index_of(hit: Dictionary) -> int:
	if hit.is_empty():
		return -1
	var node: Node = hit["collider"] as Node
	while node != null and not node.has_meta(&"building_index"):
		node = node.get_parent()
	return node.get_meta(&"building_index") if node != null else -1
