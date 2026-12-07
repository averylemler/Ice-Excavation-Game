extends TestCase
## Economy pacing check (Avery: "2 to 3 upgrades per level"). A simple model of
## a player: each level they mine MINED_SHARE of the ice and free the find at
## AVERAGE_CONDITION, then buy the cheapest upgrades they can afford. Fails if
## a level (before the last) pays for fewer than 2 or more than 3 upgrades.
## Re-run after changing any price, bonus or ice multiplier. Pure data, no scene.

const MINED_SHARE: float = 0.6
const AVERAGE_CONDITION: float = 0.7
## Litres of ice per cubic metre of block, after the find's own space.
const LITRES_PER_M3: float = 900.0


func test_two_to_three_upgrades_per_level() -> void:
	var levels: LevelList = load("res://data/progression.tres") as LevelList
	var economy: EconomyConfig = load("res://data/economy.tres") as EconomyConfig
	var upgrades: Array[UpgradeDefinition] = []
	for res: Resource in ResourceCatalog.load_all("res://data/upgrades"):
		upgrades.append(res as UpgradeDefinition)
	var owned: Dictionary[StringName, bool] = {}
	var money: float = 0.0
	for i: int in levels.levels.size():
		var def: SpecimenDefinition = levels.levels[i]
		var size: Vector3 = def.block_size
		money += size.x * size.y * size.z * LITRES_PER_M3 * MINED_SHARE * economy.price_per_litre * def.ice_price_multiplier
		money += def.base_bonus * AVERAGE_CONDITION
		var bought: PackedStringArray = PackedStringArray()
		while true:
			var pick: UpgradeDefinition = _cheapest_affordable(upgrades, owned, money)
			if pick == null:
				break
			money -= pick.cost
			owned[pick.id] = true
			bought.append(String(pick.id))
		Log.info(&"debug", "level %d %s: buys %s" % [i + 1, def.id, ", ".join(bought)])
		if i < levels.levels.size() - 1:
			check(bought.size() >= 2 and bought.size() <= 3, "%s pays for 2-3 upgrades (got %d)" % [def.id, bought.size()])


func test_prices_climb_steeply() -> void:
	# The last tool should cost thousands of times the first (toothpick -> plasma cutter).
	var spoon: UpgradeDefinition = load("res://data/upgrades/tool_spoon.tres") as UpgradeDefinition
	var top: UpgradeDefinition = load("res://data/upgrades/tool_plasma_cutter.tres") as UpgradeDefinition
	check(top.cost >= spoon.cost * 10000, "plasma cutter costs at least 10,000x the spoon")


func _cheapest_affordable(all: Array[UpgradeDefinition], owned: Dictionary[StringName, bool], money: float) -> UpgradeDefinition:
	var best: UpgradeDefinition = null
	for def: UpgradeDefinition in all:
		if owned.has(def.id) or def.cost > money:
			continue
		if def.requires != &"" and not owned.has(def.requires):
			continue
		if best == null or def.cost < best.cost:
			best = def
	return best
