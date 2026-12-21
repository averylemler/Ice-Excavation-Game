class_name ToolUser
extends Node
## The player's "hands": holds one of the team's tools on the hotbar (owned,
## not hung on the tool rack, features/tool_rack), switches tools
## (mouse wheel or number keys), handles swing timing, aims with a raycast
## from the camera and turns a hit into IceService.request_carve() (or
## IceBlockService.request_chip() on a loose ice block). Saws don't swing
## here: features/sawing/saw_drawer.gd draws and cuts their lines.
## Only active on the PC that owns the player. Must NOT modify ice itself.

## Emitted when a swing starts (hit = true if it struck ice or the specimen).
signal swung(tool: ToolDefinition, hit: bool)
## Emitted when the held tool changes.
signal equipped(tool: ToolDefinition)
## Emitted when the tools on the hotbar changed (bought, sold, thrown away,
## hung on or taken off the tool rack, or a save loaded).
signal hotbar_changed()

@export var camera: Camera3D

var tool: ToolDefinition = null
var last_hit_point: Vector3 = Vector3.ZERO

var _active: bool = false
var _cooldown_left: float = 0.0


func _ready() -> void:
	if GameSession.upgrades != null:
		GameSession.upgrades.tools_changed.connect(func() -> void:
			equip_best()
			hotbar_changed.emit())
	if GameSession.tool_rack != null:
		GameSession.tool_rack.rack_changed.connect(_on_rack_changed)
	equip_best()


## Turns tool use on/off (off for remote players and in menus).
func set_active(on: bool) -> void:
	_active = on


## True while this player may use tools (not in a menu, not a remote player).
func is_active() -> bool:
	return _active


## Plays one stroke of the held tool's animation and sound without hitting
## anything (saws working along a drawn line, SawDrawer).
func play_stroke() -> void:
	swung.emit(tool, true)


## Switches to an owned tool on the hotbar by id. Returns false if the team
## doesn't own it or it hangs on the tool rack.
func equip(tool_id: StringName) -> bool:
	var def: ToolDefinition = ToolCatalog.get_tool(tool_id)
	if def == null or not _owns(def):
		return false
	tool = def
	equipped.emit(tool)
	return true


## Holds the highest-rank ladder tool the team owns (after buying or loading).
## Heat tools are never picked here: the player switches to them by hand.
func equip_best() -> void:
	var owned: Array[ToolDefinition] = []
	owned.assign(owned_tools().filter(func(t: ToolDefinition) -> bool: return not t.melts))
	if not owned.is_empty():
		equip(owned[owned.size() - 1].id)


## Switches to the next (+1) or previous (-1) owned tool, wrapping around.
func cycle(step: int) -> void:
	var owned: Array[ToolDefinition] = owned_tools()
	if owned.is_empty():
		return
	var i: int = maxi(0, owned.find(tool))
	equip(owned[posmod(i + step, owned.size())].id)


## Tools on the hotbar (owned and not on the tool rack), toothpick first.
func owned_tools() -> Array[ToolDefinition]:
	if GameSession.upgrades == null:
		var starters: Array[ToolDefinition] = []
		starters.assign(ToolCatalog.get_all().filter(func(t: ToolDefinition) -> bool: return t.starts_owned))
		return starters
	if GameSession.tool_rack != null:
		return GameSession.tool_rack.hotbar_tools()
	return GameSession.upgrades.get_owned_tools()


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
	return PackedStringArray(["tool: %s (rank %d, cuts tier %d, beam %.2f m, pack share %.2f)" % [tool.id, tool.rank,
			tool.tier, tool.beam_length, tool.pack_share], " ".join(parts),
			"last hit %s" % last_hit_point.snapped(Vector3.ONE * 0.01)])


func _unhandled_input(event: InputEvent) -> void:
	if not _active or Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		return
	if event.is_action_pressed(InputActions.TOOL_NEXT):
		cycle(1)
	elif event.is_action_pressed(InputActions.TOOL_PREV):
		cycle(-1)
	else:
		for slot: int in InputActions.TOOL_SLOTS.size():
			if event.is_action_pressed(InputActions.TOOL_SLOTS[slot]):
				var owned: Array[ToolDefinition] = owned_tools()
				if slot < owned.size():
					equip(owned[slot].id)


func _process(delta: float) -> void:
	_cooldown_left = maxf(0.0, _cooldown_left - delta)
	if not _active or tool == null or not GameSession.is_active():
		return
	if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED or tool.cuts_lines():
		return  # saws don't chip: SawDrawer draws and cuts lines with them
	if _cooldown_left <= 0.0 and Input.is_action_pressed(InputActions.USE_TOOL):
		_swing()


func _owns(def: ToolDefinition) -> bool:
	if GameSession.upgrades == null:
		return def.starts_owned
	return GameSession.upgrades.owns_tool(def.id) and (GameSession.tool_rack == null or not GameSession.tool_rack.is_racked(def.id))


# The rack changed: keep the held tool unless it just went onto the rack.
func _on_rack_changed() -> void:
	if tool == null or not _owns(tool):
		equip_best()
	hotbar_changed.emit()


func _swing() -> void:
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
		if collider.has_meta(&"ice_block_id") and GameSession.blocks != null:
			GameSession.blocks.request_chip(collider.get_meta(&"ice_block_id") as int, last_hit_point, aim, tool.id)
		else:
			GameSession.ice.request_carve(last_hit_point, aim, tool.id)
	swung.emit(tool, struck)
