extends TestCase
## Stat math (features/upgrades/stat_block.gd).


func _mod(stat: StringName, add: float, mult: float) -> StatModifier:
	var m: StatModifier = StatModifier.new()
	m.stat = stat
	m.add = add
	m.multiply = mult
	return m


func test_no_modifiers_returns_base() -> void:
	var base: Dictionary[StringName, float] = {StatIds.BRUSH_RADIUS: 0.09}
	check_near(StatBlock.apply(base, [])[StatIds.BRUSH_RADIUS], 0.09, 0.00001, "unchanged")


func test_multiply() -> void:
	var base: Dictionary[StringName, float] = {StatIds.BRUSH_RADIUS: 0.1}
	var out: Dictionary[StringName, float] = StatBlock.apply(base, [_mod(StatIds.BRUSH_RADIUS, 0.0, 1.4)])
	check_near(out[StatIds.BRUSH_RADIUS], 0.14, 0.00001, "+40 %")


func test_add_then_multiply() -> void:
	var base: Dictionary[StringName, float] = {StatIds.PACK_CAPACITY: 60.0}
	var mods: Array[StatModifier] = [_mod(StatIds.PACK_CAPACITY, 20.0, 1.0), _mod(StatIds.PACK_CAPACITY, 0.0, 1.5)]
	check_near(StatBlock.apply(base, mods)[StatIds.PACK_CAPACITY], 120.0, 0.0001, "(60 + 20) * 1.5")


func test_ignores_unrelated_stats() -> void:
	var base: Dictionary[StringName, float] = {StatIds.REACH: 2.0}
	var out: Dictionary[StringName, float] = StatBlock.apply(base, [_mod(StatIds.BRUSH_RADIUS, 1.0, 2.0)])
	check_eq(out.size(), 1, "no new stats appear")
	check_near(out[StatIds.REACH], 2.0, 0.00001, "reach unchanged")


func test_tool_ladder_data() -> void:
	# DECISIONS "Tool ladder": every tool is a step up from the one before, and each paid tool
	# has exactly one shop upgrade that needs the previous tool.
	var tools: Array[ToolDefinition] = ToolCatalog.get_ladder()
	check_eq(tools[0].id, &"toothpick", "the ladder starts with the toothpick")
	check(tools[0].starts_owned, "toothpick is owned from the start")
	var prev_cost: int = 0
	for i: int in range(1, tools.size()):
		check(tools[i].chip_volume() > tools[i - 1].chip_volume(), "%s clears more per swing than %s" % [tools[i].id, tools[i - 1].id])
		check(tools[i].tier >= tools[i - 1].tier, "%s cuts at least what %s cuts" % [tools[i].id, tools[i - 1].id])
		check(tools[i].rank > tools[i - 1].rank, "%s has its own place on the ladder" % tools[i].id)
		check(not tools[i].starts_owned, "%s must be bought" % tools[i].id)
		var def: UpgradeDefinition = load("res://data/upgrades/tool_%s.tres" % tools[i].id) as UpgradeDefinition
		check(def != null and def.unlocks_tool == tools[i].id, "shop upgrade for %s" % tools[i].id)
		if def != null:
			check(def.cost > prev_cost, "%s costs more than the tool before" % tools[i].id)
			var needs: StringName = &"" if i == 1 else StringName("tool_%s" % tools[i - 1].id)
			check_eq(def.requires, needs, "%s needs the previous tool" % tools[i].id)
			prev_cost = def.cost
