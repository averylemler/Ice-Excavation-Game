extends TestCase
## Late-game tools (Avery 2026-12-08): the new ladder steps, beam tools that
## cut a capsule (ice auger, steam / thermal lance, mining laser), and the
## twist that fast tools hurt finds while gentle ones don't.
## See DECISIONS "Late-game tools and beams".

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


func _dig(x: float, z: float, tool: StringName) -> void:
	GameSession.ice._last_swing_msec.clear()
	GameSession.inventory.host_remove_ice(1, 99999.0)
	GameSession.ice.request_carve(terrain.to_global(Vector3(x, terrain.surface_y() + 0.01, z)), Vector3.DOWN, tool)


func test_new_tools_are_in_the_shop_in_order() -> void:
	var ladder: PackedStringArray = PackedStringArray()
	for tool: ToolDefinition in ToolCatalog.get_ladder():
		ladder.append(String(tool.id))
	check_eq(",".join(ladder), "toothpick,spoon,chisel,ice_pick,hand_saw,steel_pickaxe,ice_auger,"
			+ "power_chisel,chainsaw,jackhammer,thermal_drill,plasma_cutter,mining_laser", "the tool ladder")
	var heat: PackedStringArray = PackedStringArray()
	var prev_cost: int = 0
	var prev_id: StringName = &"scanner_1"
	for tool: ToolDefinition in ToolCatalog.get_heat_tools():
		heat.append(String(tool.id))
		var def: UpgradeDefinition = GameSession.upgrades.get_tool_upgrade(tool.id)
		check(def != null and def.cost > prev_cost, "%s costs more than the heat tool before" % tool.id)
		if def != null:
			check_eq(def.requires, prev_id, "%s needs the heat tool before" % tool.id)
			prev_cost = def.cost
			prev_id = def.id
	check_eq(",".join(heat), "hair_dryer,heat_gun,blowtorch,steam_lance,thermal_lance", "the heat tools")
	for tier: int in range(1, 10):
		var needed: ToolDefinition = ToolCatalog.get_tier(tier)
		check(needed == null or not needed.melts, "hard-layer hints never name a heat tool")
	check(ToolCatalog.get_coming_later().size() == 1, "only the nano scalpel is still coming later")


func test_beam_ops_go_over_the_network() -> void:
	var op: CarveOp = CarveOp.create(Vector3(1, 2, 3), 0.1, 0.0, 3)
	op.length = 0.7
	op.axis = Vector3.DOWN
	var back: CarveOp = CarveOp.from_dict(op.to_dict())
	check_near(back.length, 0.7, 0.0001, "beam length is sent")
	check(back.axis.is_equal_approx(Vector3.DOWN), "beam direction is sent")
	check_eq(CarveOp.from_dict(CarveOp.create(Vector3.ONE, 0.1, 0.0, 1).to_dict()).length, 0.0, "a ball stays a ball")
	check_eq(back.axis_points(0.1).size(), 8, "damage is checked along the whole beam")


func test_auger_drills_deep_and_narrow() -> void:
	GameSession.upgrades.host_unlock(&"tool_ice_auger")
	var top: float = terrain.surface_y()
	_dig(21.0, 23.0, &"ice_auger")
	check_eq(GameSession.ice.total_carves, 1, "the auger drilled")
	check(terrain.sample(Vector3(21.0, top - 0.6, 23.0)) > 0.0, "the hole goes 60 cm down")
	check(terrain.sample(Vector3(21.25, top - 0.3, 23.0)) < 0.0, "but stays narrow")
	_dig(24.0, 23.0, &"hand_saw")
	check_eq(GameSession.ice.total_carves, 1, "can't use the hand saw before buying it")


func test_mining_laser_cuts_far_and_never_harms_finds() -> void:
	var laser: ToolDefinition = ToolCatalog.get_tool(&"mining_laser")
	check(laser.reach >= 8.0 and laser.beam_length >= 2.0, "long range, long beam")
	check_eq(laser.find_safety(), "Never harms finds", "the tech tree says it is safe")
	check_eq(ToolCatalog.get_tool(&"chainsaw").find_safety(), "Rough on finds", "the chainsaw is not")
	var specimens: SpecimenService = GameSession.specimen
	var buried: Array[int] = []  # two finds deep in the ice, not in the mounds
	for i: int in specimens.finds.size():
		if specimens.finds[i].position.y < terrain.surface_y() - 4.0 and buried.size() < 2:
			buried.append(i)
	check_eq(buried.size(), 2, "two buried finds to test on")
	if buried.size() < 2:
		return
	GameSession.upgrades.host_unlock(&"tool_mining_laser")
	GameSession.upgrades.host_unlock(&"tool_chainsaw")
	_hit_find(buried[0], &"mining_laser", Vector3.UP * 0.3)
	check_eq(GameSession.ice.total_carves, 1, "the laser fired")
	check_near(specimens.condition_of(buried[0]), 100.0, 0.0001, "the laser went straight through a find unharmed")
	_hit_find(buried[1], &"chainsaw", Vector3.ZERO)
	check(specimens.condition_of(buried[1]) < 100.0, "the chainsaw damaged a find")


func _hit_find(index: int, tool: StringName, offset: Vector3) -> void:
	GameSession.ice._last_swing_msec.clear()
	GameSession.inventory.host_remove_ice(1, 99999.0)
	GameSession.ice.request_carve(GameSession.specimen.finds[index].global_position + offset, Vector3.DOWN, tool)
