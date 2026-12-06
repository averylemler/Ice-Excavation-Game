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


func test_sharpened_pick_data() -> void:
	var def: UpgradeDefinition = load("res://data/upgrades/sharpened_pick.tres") as UpgradeDefinition
	var tool: ToolDefinition = load("res://data/tools/ice_pick.tres") as ToolDefinition
	var out: Dictionary[StringName, float] = StatBlock.apply(tool.base_stats(), def.modifiers)
	check_near(out[StatIds.BRUSH_RADIUS], tool.brush_radius * 1.4, 0.00001, "Sharpened Pick = +40 % chip radius")
