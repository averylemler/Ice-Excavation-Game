class_name RappelPlacer
extends Node
## The local player's H key in the open pit: finds the edge of the drop in
## front of you (the pit rim or a ledge you dug) and asks RappelService to
## hang a rope there, from a hook at your feet down to the floor below.
## Added to the local player by the pit level. Only calls request_*.
## Must NOT change game state.

const STEP: float = 0.2
const DOWN_REACH: float = 120.0
const PAST_EDGE: float = 0.25

var _service: RappelService = null
var _player: PlayerController = null


## Connects to the service and the player it acts for.
func bind(service: RappelService, player: PlayerController) -> void:
	_service = service
	_player = player


## Looks for a drop ahead of the player and asks for a rope there. Returns the
## hook position it asked for (or the player's feet if there is no drop).
func place() -> Vector3:
	var feet: Vector3 = _player.global_position
	var forward: Vector3 = -_player.global_basis.z
	forward.y = 0.0
	forward = forward.normalized()
	var space: PhysicsDirectSpaceState3D = _player.get_world_3d().direct_space_state
	var d: float = STEP
	while d <= _service.config.edge_search:
		var floor_y: float = _floor_below(space, feet + forward * d)
		if feet.y - floor_y >= _service.config.min_drop:
			var at: Vector3 = feet + forward * (d + PAST_EDGE)
			var bottom: float = minf(floor_y, _floor_below(space, at))
			var top: Vector3 = Vector3(at.x, feet.y + 0.3, at.z)
			_service.request_place_rope(top, bottom)
			return top
		d += STEP
	_service.request_place_rope(feet, feet.y)  # the host explains why not
	return feet


func _floor_below(space: PhysicsDirectSpaceState3D, at: Vector3) -> float:
	var from: Vector3 = at + Vector3.UP * 0.6
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
			from, from + Vector3.DOWN * DOWN_REACH, PhysicsLayers.ICE_WALK | PhysicsLayers.WORLD)
	query.exclude = [_player.get_rid()]
	var hit: Dictionary = space.intersect_ray(query)
	if hit.is_empty():
		return at.y - DOWN_REACH
	var pos: Vector3 = hit["position"]
	return pos.y


func _unhandled_input(event: InputEvent) -> void:
	if _player == null or not _player.input_enabled or Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		return
	if event.is_action_pressed(InputActions.PLACE_ROPE):
		place()
		get_viewport().set_input_as_handled()
