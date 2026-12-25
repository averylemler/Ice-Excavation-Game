class_name BalanceShop
extends RefCounted
## What a simulated player buys. It always saves for one thing: the upgrade
## (or bear) it can unlock now with the lowest price / want, where the wants
## per category come from its BalanceStyle. Must NOT invent prices.

const BEAR: StringName = &"bear"

var _run: BalanceRun = null
var _crew: BalanceCrew = null


## Buys for `run`, hires into `crew`.
func setup(run: BalanceRun, crew: BalanceCrew) -> void:
	_run = run
	_crew = crew


## Buys everything it is saving for that it can afford. Call at the shop.
func visit() -> void:
	var goal: Dictionary = next_goal()
	while not goal.is_empty() and _run.money >= (goal["cost"] as float):
		if goal["id"] == BEAR:
			_run.pay(goal["cost"] as float, BEAR)
			_crew.hire()
		else:
			_run.buy(goal["def"] as UpgradeDefinition, goal["cost"] as float)
		goal = next_goal()


## True if a trip to the shop would buy something.
func can_buy() -> bool:
	var goal: Dictionary = next_goal()
	return not goal.is_empty() and _run.money >= (goal["cost"] as float)


## {"id", "def" (null for a bear), "cost"} it is saving for, or {}.
func next_goal() -> Dictionary:
	var best: Dictionary = {}
	var best_score: float = INF
	for id: StringName in _run.world.upgrades:
		var def: UpgradeDefinition = _run.world.upgrades[id]
		var want: float = _run.style.want(def.category, def.branch)
		if want <= 0.0 or _run.owns(id) or (def.requires != &"" and not _run.owns(def.requires)) or def.min_depth > _run.deepest_cut:
			continue
		var cost: float = def.cost + build_cost(id)
		if cost / want < best_score:
			best_score = cost / want
			best = {"id": id, "def": def, "cost": cost}
	var bear_want: float = _run.style.want(&"automation", "Bears")
	if _run.style.hires_bears and _crew.bears.size() < _run.world.workers.max_bears and _run.igloos() >= _run.world.workers.igloos_needed:
		var cost: float = bear_cost()
		if cost / bear_want < best_score:
			best = {"id": BEAR, "def": null, "cost": cost}
	return best


## Dollars it would take to buy everything the shop still sells.
func cost_of_everything_left() -> float:
	var total: float = 0.0
	for id: StringName in _run.world.upgrades:
		if not _run.owns(id):
			total += _run.world.upgrades[id].cost
	return total


## What the next bear costs (WorkerCrew.next_cost()).
func bear_cost() -> float:
	var workers: WorkerConfig = _run.world.workers
	return roundi(workers.hire_cost * pow(workers.cost_growth, _crew.bears.size()) * _run.stat(StatIds.BEAR_HIRE_COST, 1.0))


## Dollars spent on the machines and belts an upgrade is useless without.
func build_cost(id: StringName) -> float:
	var auto: AutomationConfig = _run.world.automation
	match id:
		auto.hopper_upgrade, auto.polisher_upgrade:
			return auto.machine_first_price
		auto.line_upgrade:
			return auto.machine_first_price + auto.belt_price_per_metre * _run.world.assumed.belt_metres
	return 0.0
