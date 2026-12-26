class_name BalanceRun
extends RefCounted
## One simulated playthrough's state: clock, wallet, upgrades, finds and the
## log the scorecard reads. BalancePlayer decides what to do, BalanceShop
## what to buy, BalanceCrew what bears and robots dig; they change the state
## only through the methods here. Must NOT touch the real game's services.

## Where money came from.
enum Income { ICE, FINDS, CREW, OTHER }

var world: BalanceWorld = null
var style: BalanceStyle = null
## Seconds played.
var time: float = 0.0
var money: float = 0.0
var owned: Dictionary[StringName, bool] = {}
## Each: {"def", "layer": int, "at": Vector3 (x, metres down, z), "top": float,
## "size": Vector3, "cube" (ice bears leave round it), "clear" (what a player
## digs round it), "hug" (chipped carefully): litres, "opened" (a bear dug
## down to it), "freed", "claimed" (a bear is on it): bool}.
var finds: Array[Dictionary] = []
var collected: Dictionary[StringName, bool] = {}
var closed_cases: Dictionary[StringName, bool] = {}
## Deepest the player's own shaft goes, and the deepest anything has cut (m).
var shaft_depth: float = 0.0
var deepest_cut: float = 0.0
## Places already open to walk from: (x, metres down, z).
var open_spots: Array[Vector3] = []
var finished: bool = false

# The log.
var income: PackedFloat64Array = PackedFloat64Array([0.0, 0.0, 0.0, 0.0])
## Per layer the player was in: seconds, and dollars by Income.
var layer_seconds: PackedFloat64Array = PackedFloat64Array()
var layer_income: Array[PackedFloat64Array] = []
var layer_travel: PackedFloat64Array = PackedFloat64Array()
## Time (s) the player first dug in each layer (-1 = never).
var layer_reached: PackedFloat64Array = PackedFloat64Array()
## Each: {"t", "id", "cost", "layer"}.
var purchases: Array[Dictionary] = []
var find_times: PackedFloat64Array = PackedFloat64Array()
var all_finds_time: float = -1.0
var claimed_time: float = -1.0
## When the wallet could buy everything left in the shop, and when Bearville was finished (-1 = never).
var rich_time: float = -1.0
var town_done_time: float = -1.0
## Each: [seconds, metres down, dollars earned so far], every 5 minutes.
var samples: Array[PackedFloat64Array] = []
var litres_sold: float = 0.0
var town_buildings: int = 0
var town_grade: int = -1

var _town_progress: float = 0.0
var _town_plan_igloos: int = 0
var _modifiers: Array[StatModifier] = []
var _stats: Dictionary[StringName, float] = {}


## A new game in the pit of `seed`, played in `p_style`.
func setup(p_world: BalanceWorld, p_style: BalanceStyle, seed: int) -> void:
	world = p_world
	style = p_style
	money = world.economy.starting_money
	var layers: int = world.pit.layers.size()
	layer_seconds.resize(layers)
	layer_travel.resize(layers)
	layer_reached.resize(layers)
	layer_reached.fill(-1.0)
	for i: int in layers:
		layer_income.append(PackedFloat64Array([0.0, 0.0, 0.0, 0.0]))
	var wanted: PackedStringArray = PackedStringArray()
	for id: StringName in PitFindPlan.all_kinds(world.pit):
		wanted.append(String(id))
	var depth: float = world.pit.depth()
	for entry: Dictionary in PitLayout.place(world.pit, seed, wanted):
		_add_find(entry, depth)
	open_spots.append(Vector3(world.pit.camp_center.x, 0.0, world.pit.camp_center.y + world.pit.camp_size.y * 0.5 + 1.0))


## `stat` after every owned upgrade, like UpgradeService.get_stat().
func stat(id: StringName, base: float) -> float:
	if not _stats.has(id):
		# Every upgrade adds or multiplies: keep both parts so any base works.
		var one: Dictionary[StringName, float] = StatBlock.apply({id: 1.0}, _modifiers)
		var zero: Dictionary[StringName, float] = StatBlock.apply({id: 0.0}, _modifiers)
		_stats[id] = one[id] - zero[id]
		_stats[StringName("+" + id)] = zero[id]
	return base * _stats[id] + _stats[StringName("+" + id)]


## True if the team owns upgrade `id`.
func owns(id: StringName) -> bool:
	return owned.has(id)


## Dollars per value litre right now.
func price() -> float:
	return stat(StatIds.SELL_PRICE, world.economy.price_per_litre)


## Adds upgrade `def` for `cost` dollars (the upgrade and anything built with it).
func buy(def: UpgradeDefinition, cost: float) -> void:
	money -= cost
	owned[def.id] = true
	_modifiers.append_array(def.modifiers)
	_stats.clear()
	purchases.append({"t": time, "id": def.id, "cost": cost, "layer": current_layer()})


## Pays for something that isn't an upgrade (a bear, wages).
func pay(cost: float, id: StringName = &"") -> void:
	money -= cost
	if id != &"":
		purchases.append({"t": time, "id": id, "cost": cost, "layer": current_layer()})


## Money comes in.
func earn(dollars: float, from: Income) -> void:
	money += dollars
	income[from] += dollars
	layer_income[current_layer()][from] += dollars


## Ice is sold: `value` value-litres from `litres` of ice whose best layer is `layer`.
func sell(litres: float, value: float, layer: int, from: Income) -> void:
	if value <= 0.0:
		return
	earn(value * price(), from)
	litres_sold += litres
	_grow_town(litres, layer)


## The deepest layer the player has dug in.
func current_layer() -> int:
	for i: int in range(layer_reached.size() - 1, -1, -1):
		if layer_reached[i] >= 0.0:
			return i
	return 0


## The player dug in `layer`, `depth` metres down.
func dug_at(layer: int, depth: float) -> void:
	deepest_cut = maxf(deepest_cut, depth)
	if layer_reached[layer] < 0.0:
		layer_reached[layer] = time


## The clock moves on. `travel` = the player is walking, not digging.
func pass_time(seconds: float, travel: bool) -> void:
	var before: int = int(time / 300.0)
	time += seconds
	layer_seconds[current_layer()] += seconds
	if travel:
		layer_travel[current_layer()] += seconds
	if int(time / 300.0) > before:
		samples.append(PackedFloat64Array([time, deepest_cut, total_income()]))


## Dollars earned so far, from everything.
func total_income() -> float:
	return income[0] + income[1] + income[2] + income[3]


## Find `index` is free: the owl pays, cold cases may close.
func free_find(index: int) -> void:
	var find: Dictionary = finds[index]
	var def: SpecimenDefinition = find["def"]
	find["freed"] = true
	collected[def.id] = true
	find_times.append(time)
	earn(def.base_bonus * world.assumed.find_condition * stat(StatIds.FIND_BONUS, 1.0), Income.FINDS)
	for case: ColdCaseDefinition in world.cases:
		if not closed_cases.has(case.id) and case.find_ids.all(func(id: StringName) -> bool: return collected.has(id)):
			closed_cases[case.id] = true
			earn(case.reward, Income.OTHER)
	open_spots.append(find["at"] as Vector3)
	if finds.all(func(f: Dictionary) -> bool: return f["freed"]):
		all_finds_time = time


## Igloos standing in Bearville (bears come once there are enough).
func igloos() -> int:
	return _town_plan_igloos


func _grow_town(litres: float, layer: int) -> void:
	var village: VillageConfig = world.village
	town_grade = maxi(town_grade, layer)
	_town_progress += litres
	var cap: int = mini(village.buildings_per_layer[clampi(town_grade, 0, village.buildings_per_layer.size() - 1)], village.plan.size())
	while town_buildings < village.plan.size():
		var need: float = village.first_building_litres * pow(village.building_growth, town_buildings) * stat(StatIds.BUILD_COST, 1.0)
		if town_buildings >= cap:  # waits for deeper ice, partly built
			_town_progress = minf(_town_progress, need * village.waiting_fraction)
			return
		if _town_progress < need:
			return
		_town_progress -= need
		if world.workers.igloo_kinds.has(village.plan[town_buildings]):
			_town_plan_igloos += 1
		town_buildings += 1
		if town_buildings == village.plan.size():
			town_done_time = time


func _add_find(entry: Dictionary, depth: float) -> void:
	var def: SpecimenDefinition = entry["definition"]
	var box: AABB = entry["box"]
	var layer: int = entry["layer"]
	var centre: Vector3 = box.get_center()
	var hug: float = world.hug_litres[def.id]
	# The cube of ice left when bears or robots dug round it, less the careful part.
	var shell: AABB = box.grow(world.automation.find_shell)
	var cube: float = maxf(shell.get_volume() * 1000.0 - world.body_litres[def.id] - hug, 0.0)
	var wide: float = world.assumed.trench_width
	var trench: float = (box.size.x + box.size.z + 2.0 * wide) * wide * box.size.y * 1000.0
	finds.append({"def": def, "layer": layer, "at": Vector3(centre.x, maxf(depth - centre.y, 0.0), centre.z),
		"top": maxf(depth - box.end.y, 0.0), "size": box.size, "cube": cube, "clear": minf(cube, box.get_volume() * 1000.0) + trench,
		"hug": hug, "opened": false, "freed": false, "claimed": false})
