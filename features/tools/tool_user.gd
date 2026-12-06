class_name ToolUser
extends Node
## The player's "hands": holds the current tool, handles swing timing, aims
## with a raycast from the camera and turns a hit into IceService.request_carve().
## Only active on the PC that owns the player. Must NOT modify ice itself.

## Emitted when a swing starts (hit = true if it struck ice or the specimen).
## precise = the gentle right-click chip.
signal swung(tool: ToolDefinition, hit: bool, precise: bool)
signal equipped(tool: ToolDefinition)

## Tool the player starts with.
@export var starting_tool_id: StringName = &"ice_pick"
@export var camera: Camera3D

var tool: ToolDefinition = null
var last_hit_point: Vector3 = Vector3.ZERO

var _active: bool = false
var _cooldown_left: float = 0.0


func _ready() -> void:
	equip(starting_tool_id)


## Turns tool use on/off (off for remote players and in menus).
func set_active(on: bool) -> void:
	_active = on


## Switches to another tool by id.
func equip(tool_id: StringName) -> void:
	var def: ToolDefinition = ToolCatalog.get_tool(tool_id)
	if def == null:
		return
	tool = def
	equipped.emit(tool)


## Final stats of the held tool (base + upgrades).
func current_stats() -> Dictionary[StringName, float]:
	if GameSession.upgrades == null:
		return tool.base_stats()
	return GameSession.upgrades.get_tool_stats(tool)


## Lines for the debug overlay's tools panel.
func debug_lines() -> PackedStringArray:
	var stats: Dictionary[StringName, float] = current_stats()
	var parts: PackedStringArray = PackedStringArray()
	for key: StringName in stats:
		parts.append("%s=%.3f" % [key, stats[key]])
	return PackedStringArray(["tool: %s" % tool.id, " ".join(parts), "last hit %s" % last_hit_point.snapped(Vector3.ONE * 0.01)])


func _process(delta: float) -> void:
	_cooldown_left = maxf(0.0, _cooldown_left - delta)
	if not _active or tool == null or not GameSession.is_active():
		return
	if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		return
	if _cooldown_left > 0.0:
		return
	if Input.is_action_pressed(InputActions.USE_TOOL):
		_swing(false)
	elif Input.is_action_pressed(InputActions.PRECISE_TOOL):
		_swing(true)


func _swing(precise: bool) -> void:
	var stats: Dictionary[StringName, float] = current_stats()
	_cooldown_left = stats[StatIds.SWING_COOLDOWN]
	var from: Vector3 = camera.global_position
	var aim: Vector3 = -camera.global_basis.z
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
			from, from + aim * stats[StatIds.REACH], PhysicsLayers.ICE | PhysicsLayers.SPECIMEN | PhysicsLayers.WORLD)
	var hit: Dictionary = camera.get_world_3d().direct_space_state.intersect_ray(query)
	var collider: CollisionObject3D = hit.get("collider") as CollisionObject3D
	var struck: bool = collider != null and (collider.collision_layer & (PhysicsLayers.ICE | PhysicsLayers.SPECIMEN)) != 0
	if struck:
		last_hit_point = hit["position"]
		GameSession.ice.request_carve(last_hit_point, aim, tool.id, precise)
	swung.emit(tool, struck, precise)
