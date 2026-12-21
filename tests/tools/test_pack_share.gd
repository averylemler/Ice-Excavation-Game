extends TestCase
## Late tools put less ice in the pack per hit (Avery 2026-12-20: from the
## Steel Pickaxe on each hit filled the pack too fast; the early tools stay
## as they are). See DECISIONS "Late tools keep part of each chip".

const SEED: int = 4242

var level: Node3D = null
var terrain: PitTerrain = null


func test_early_tools_unchanged_late_tools_keep_less() -> void:
	var pickaxe: int = ToolCatalog.get_tool(&"steel_pickaxe").rank
	var last: float = 1.0
	for tool: ToolDefinition in ToolCatalog.get_ladder():
		if tool.rank < pickaxe:
			check_eq(tool.pack_share, 1.0, "%s keeps all its ice" % tool.id)
		elif tool.cuts_lines() or tool.id == &"nano_scalpel":
			continue  # saws make blocks; the scalpel's chips are tiny
		else:
			check(tool.pack_share < 1.0, "%s keeps less (%.2f)" % [tool.id, tool.pack_share])
			check(tool.pack_share <= last, "%s keeps no more than the tool before it" % tool.id)
			last = tool.pack_share
	for tool: ToolDefinition in ToolCatalog.get_heat_tools():
		check_eq(tool.pack_share, 1.0, "heat tool %s unchanged" % tool.id)


func test_a_power_chisel_hit_fills_the_pack_by_its_share() -> void:
	level = (load("res://levels/pit_site.tscn") as PackedScene).instantiate() as Node3D
	tree.root.add_child(level)
	await wait_frames(3)
	GameSession.pit.host_start_pit(SEED)
	terrain = GameSession.ice.block as PitTerrain
	GameSession.upgrades.host_unlock(&"tool_power_chisel")
	for id: StringName in [&"tool_spoon", &"tool_chisel", &"tool_ice_pick", &"tool_hand_saw", &"tool_steel_pickaxe",
			&"tool_ice_auger", &"tool_power_chisel"]:
		GameSession.upgrades.host_unlock(id)
	for i: int in range(1, 7):
		GameSession.upgrades.host_unlock(StringName("bigger_pack_%d" % i))
	GameSession.inventory.host_remove_ice(1, 99999.0)
	await wait_frames(2)
	var dug: Array[float] = []
	GameSession.ice.carve_applied.connect(func(_op: CarveOp, result: IceCarveResult, _peer: int) -> void:
		dug.append(result.total_litres()))
	GameSession.ice.request_carve(terrain.to_global(Vector3(21.0, terrain.surface_y() + 0.01, 23.0)), Vector3.DOWN,
			&"power_chisel")
	check_eq(dug.size(), 1, "one chip")
	if not dug.is_empty():
		var share: float = ToolCatalog.get_tool(&"power_chisel").pack_share
		check(dug[0] > 5.0, "the chip dug out a fair amount of ice (%.1f L)" % dug[0])
		check_near(GameSession.inventory.get_litres(1), dug[0] * share, 0.01, "only its share went into the pack")
	SaveService.delete_save()
	level.queue_free()
	await wait_frames(2)
