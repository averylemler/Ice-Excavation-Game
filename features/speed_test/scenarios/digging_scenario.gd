extends SpeedScenario
## Jackhammering the walls of a room 4 m down at the tool's own pace, slowly
## turning: chips, new ice meshes, loose pieces.

const TOOL: StringName = &"jackhammer"
const ROOM: Vector2 = Vector2(20.0, 27.0)
const REACH: float = 4.0

var _wait: int = 0


func set_up() -> void:
	rig.stand_at(await rig.dig_room(ROOM, 1.5, 4.2))
	rig.player.tool_user.equip(TOOL)
	_wait = maxi(1, roundi(ToolCatalog.get_tool(TOOL).swing_cooldown * 60.0))


func step(index: int) -> void:
	rig.look(TAU * index / 480.0, -0.15 + 0.35 * sin(index * 0.05))
	if index % _wait != 0:
		return
	GameSession.inventory.host_remove_ice(1, 99999.0)  # never a full pack
	var hit: Vector3 = rig.ice_ahead(REACH)
	if hit != Vector3.INF:
		GameSession.ice.request_carve(hit, -rig.player.camera.global_basis.z, TOOL)
