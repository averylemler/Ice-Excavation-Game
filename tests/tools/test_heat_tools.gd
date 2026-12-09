extends TestCase
## Heat tools (hair dryer, heat gun): a smooth melt, a side branch of the
## shop, and melt water that only counts with the Water Canister.
## See DECISIONS "Heat tools".

const SEED: int = 4242

var level: Node3D = null
var terrain: PitTerrain = null


func before_each() -> void:
	level = (load("res://levels/pit_site.tscn") as PackedScene).instantiate() as Node3D
	tree.root.add_child(level)
	await wait_frames(3)
	GameSession.pit.host_start_pit(SEED)
	terrain = GameSession.ice.block as PitTerrain
	await wait_frames(2)


func after_each() -> void:
	SaveService.delete_save()
	level.queue_free()
	await wait_frames(2)


func _melt(x: float, z: float, tool: StringName) -> void:
	GameSession.ice._last_swing_msec.clear()
	GameSession.ice.request_carve(terrain.to_global(Vector3(x, terrain.surface_y() + 0.01, z)), Vector3.DOWN, tool)


func test_heat_tools_are_a_side_branch() -> void:
	var heat: Array[ToolDefinition] = ToolCatalog.get_heat_tools()
	check_eq(heat.size(), 5, "hair dryer, heat gun, blowtorch, steam lance, thermal lance")
	for tool: ToolDefinition in heat:
		check(tool.melts and tool.roughness == 0.0, "%s melts smoothly" % tool.id)
		check(tool.water_value_ratio < 0.5, "%s water is worth much less than ice" % tool.id)
		check(GameSession.upgrades.get_tool_upgrade(tool.id) != null, "%s is sold in the shop" % tool.id)
	for tool: ToolDefinition in ToolCatalog.get_ladder():
		check(not tool.melts, "%s is a chipping tool" % tool.id)
	for tier: int in range(1, 9):
		var needed: ToolDefinition = ToolCatalog.get_tier(tier)
		check(needed == null or not needed.melts, "hard-layer hints never name a heat tool")
	var canister: UpgradeDefinition = GameSession.upgrades.get_definition(&"water_canister")
	check(canister != null and canister.requires == &"tool_hair_dryer", "Water Canister needs the hair dryer")
	var op: CarveOp = CarveOp.create(Vector3.ONE, 0.1, 0.0, 3)
	op.melt = true
	check(CarveOp.from_dict(op.to_dict()).melt, "the melt flag goes over the network")


func test_melt_water_drains_without_a_canister() -> void:
	_melt(21.0, 23.0, &"hair_dryer")
	check_eq(GameSession.ice.total_carves, 0, "can't use the hair dryer before buying it")
	GameSession.upgrades.host_unlock(&"tool_hair_dryer")
	var probe: Vector3 = Vector3(21.0, terrain.surface_y() - 0.03, 23.0)
	_melt(21.0, 23.0, &"hair_dryer")
	check_eq(GameSession.ice.total_carves, 1, "the hair dryer melted")
	check(terrain.sample(probe) > 0.0, "the ice under it is gone")
	check_near(GameSession.inventory.get_litres(1), 0.0, 0.0001, "the water drained away")
	GameSession.inventory.host_add_ice(1, GameSession.inventory.get_capacity(), 0.0)
	_melt(23.0, 21.0, &"hair_dryer")
	check_eq(GameSession.ice.total_carves, 2, "a full pack doesn't stop melting when water drains")


func test_canister_keeps_cheap_water() -> void:
	GameSession.upgrades.host_unlock(&"tool_hair_dryer")
	GameSession.upgrades.host_unlock(&"water_canister")
	check(GameSession.ice.has_water_canister(), "canister owned")
	_melt(21.0, 23.0, &"hair_dryer")
	var litres: float = GameSession.inventory.get_litres(1)
	check(litres > 0.01, "water goes in the pack (%.3f L)" % litres)
	var ratio: float = ToolCatalog.get_tool(&"hair_dryer").water_value_ratio
	check_near(GameSession.inventory.get_value(1), litres * ratio, 0.0001, "top-layer water is worth %.0f%% of ice" % (ratio * 100.0))


func test_buying_a_heat_tool_does_not_switch_to_it() -> void:
	await wait_for_loading_screen(level)
	var users: Array[Node] = level.find_children("*", "ToolUser", true, false)
	check(not users.is_empty(), "a player holds tools")
	if users.is_empty():
		return
	var user: ToolUser = users[0] as ToolUser
	GameSession.upgrades.host_unlock(&"tool_spoon")
	GameSession.upgrades.host_unlock(&"tool_hair_dryer")
	await wait_frames(1)
	check_eq(user.tool.id, &"spoon", "still holding the best chipping tool")
	var owned: Array[ToolDefinition] = user.owned_tools()
	check_eq(owned[owned.size() - 1].id, &"hair_dryer", "heat tools sit at the end of the tool bar")
