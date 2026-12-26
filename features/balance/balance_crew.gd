class_name BalanceCrew
extends RefCounted
## What hired bears and Ice Robots do while a simulated player plays: dig,
## haul, sell, cost wages. Follows WorkerService, WorkerDiggers, WorkerHaulers,
## RobotService and ConveyorService with averages instead of paths and bites.
## Assumes robots are moved to a new spot when done, and that the player
## sleeps through every night. Must NOT decide what to buy (BalanceShop).

## Ice waiting in robot bins and the hopper for the player to carry (litres, value litres).
var stored: Vector2 = Vector2.ZERO
var stored_layer: int = 0
## Job of each hired bear.
var bears: PackedStringArray = PackedStringArray()

var _run: BalanceRun = null
var _world: BalanceWorld = null
var _shop_at: Vector3 = Vector3.ZERO
var _robot_metres: PackedFloat64Array = PackedFloat64Array()
## Per digger: {"find": int (-1 = boring), "left", "total": float (litres), "at": Vector3}.
var _digs: Array[Dictionary] = []
var _day_left: float = 0.0
var _unpaid: bool = false


## Works for `run`.
func setup(run: BalanceRun) -> void:
	_run = run
	_world = run.world
	_day_left = _world.clock.day_seconds - _world.clock.start_seconds
	var centre: Vector2 = _world.pit.camp_center
	_shop_at = Vector3(centre.x, 0.0, centre.y + _world.rim_radius() + _world.village.stand_past_rim)


## Metres across from `at` to the bear shop.
func metres_to_shop(at: Vector3) -> float:
	return Vector2(at.x - _shop_at.x, at.z - _shop_at.z).length()


## Everyone works for `seconds`.
func work(seconds: float) -> void:
	_day_left -= seconds
	if _day_left <= 0.0:
		_day_left += _world.clock.day_seconds
		_sunrise()
	_robots(seconds)
	if not _unpaid and not bears.is_empty():
		_diggers(seconds)


## A bear is hired for the next job on the style's list.
func hire() -> void:
	var jobs: PackedStringArray = _run.style.bear_jobs
	bears.append(jobs[bears.size() % jobs.size()])


## Litres a second one robot digs in `layer` now.
func robot_rate(layer: int) -> float:
	return RobotBore.rate(_world.automation, _world.pit.layers[layer].value_multiplier) * _run.stat(StatIds.ROBOT_DIG_SPEED, 1.0)


## What a block line multiplies the ice's value by now.
func block_multiplier() -> float:
	var operators: int = mini(bears.count("operator"), _world.workers.max_operators)
	var out: float = _run.stat(StatIds.BLOCK_PRICE, _world.automation.block_value_multiplier) + operators * _world.workers.operator_bonus
	return out * (_world.automation.polish_value_multiplier if _run.owns(_world.automation.polisher_upgrade) else 1.0)


func _sunrise() -> void:
	_run.earn(_run.stat(StatIds.MUSEUM_TICKETS, 0.0) * _run.collected.size(), BalanceRun.Income.OTHER)
	var wages: float = bears.size() * roundi(_world.workers.daily_fee * _run.stat(StatIds.BEAR_WAGE, 1.0))
	_unpaid = _run.money < wages
	if not _unpaid:
		_run.pay(wages)


func _robots(seconds: float) -> void:
	var auto: AutomationConfig = _world.automation
	var count: int = 0
	for id: StringName in auto.robot_upgrades:
		count += 1 if _run.owns(id) else 0
	_robot_metres.resize(count)
	var line: bool = _run.owns(auto.line_upgrade)
	var room: float = auto.bin_capacity * count + (auto.hopper_capacity if _run.owns(auto.hopper_upgrade) else 0.0)
	for i: int in count:
		if not line and stored.x >= room:
			return
		var depth: float = _robot_metres[i]
		var layer: int = _world.layer_at(depth)
		var litres: float = robot_rate(layer) * seconds
		var value: float = litres * _world.pit.layers[layer].value_multiplier
		_robot_metres[i] = depth + litres / (PI * auto.bore_radius * auto.bore_radius * 1000.0)
		_run.deepest_cut = maxf(_run.deepest_cut, minf(_robot_metres[i], _world.pit.depth() - auto.floor_leave))
		if _robot_metres[i] >= _world.pit.depth() - auto.floor_leave:
			_robot_metres[i] = 0.0
		if line:
			_run.sell(litres, value * block_multiplier(), layer, BalanceRun.Income.CREW)
		else:
			var fits: float = minf(litres, room - stored.x) / litres
			stored += Vector2(litres, value) * fits
			stored_layer = maxi(stored_layer, layer)


func _diggers(seconds: float) -> void:
	var diggers: int = bears.count("digger")
	var haulers: int = bears.count("hauler")
	while _digs.size() < diggers:
		_digs.append({"find": -1, "left": 0.0, "total": 0.0, "at": _run.open_spots[0]})
	for dig: Dictionary in _digs:
		if dig["left"] <= 0.0:
			_next_dig(dig)
		var at: Vector3 = dig["at"]
		var total: float = dig["total"]
		var find: int = dig["find"]
		var depth: float = at.y * clampf(1.5 * (1.0 - (dig["left"] as float) / total), 0.05, 1.0)
		var layer: int = _world.layer_at(depth)
		var rate: float = RobotBore.rate(_world.workers.dig, _world.pit.layers[layer].value_multiplier) \
			* _run.stat(StatIds.BEAR_DIG_SPEED, 1.0) * (_world.workers.find_dig_multiplier if find >= 0 else 1.0)
		var haul: float = _haul_rate(at, depth)
		if haulers == 0:
			rate = 1.0 / (1.0 / rate + 1.0 / haul)  # digs a load, carries it up itself
		else:
			rate = minf(rate, haul * haulers / diggers)
		var litres: float = minf(rate * seconds, dig["left"] as float)
		dig["left"] = (dig["left"] as float) - litres
		_run.deepest_cut = maxf(_run.deepest_cut, depth)
		_run.sell(litres, litres * _world.pit.layers[layer].value_multiplier, layer, BalanceRun.Income.CREW)
		if (dig["left"] as float) <= 0.01 and find >= 0:
			_run.finds[find]["opened"] = true


# Litres a second one hauler brings up from `at`, `depth` metres down.
func _haul_rate(at: Vector3, depth: float) -> float:
	var bears_config: WorkerConfig = _world.workers
	var climb: float = depth
	if _run.owns(_world.machines.lift_upgrade) and depth > bears_config.lift_min_depth:
		climb *= _world.assumed.haul_climb_with_lift
	var seconds: float = 2.0 * (metres_to_shop(at) / bears_config.walk_speed + climb / bears_config.climb_speed) + bears_config.pickup_seconds
	return _run.stat(StatIds.BEAR_HAUL, bears_config.haul_litres) / seconds


# The nearest find nobody is on, or a plain bore to the bottom.
func _next_dig(dig: Dictionary) -> void:
	var from: Vector3 = dig["at"]
	var best: int = -1
	for i: int in _run.finds.size():
		var find: Dictionary = _run.finds[i]
		if find["freed"] or find["claimed"]:
			continue
		if best < 0 or from.distance_to(find["at"] as Vector3) < from.distance_to(_run.finds[best]["at"] as Vector3):
			best = i
	var r: float = _world.workers.dig.bore_radius
	var bore: float = PI * r * r * 1000.0
	dig["find"] = best
	if best < 0:
		dig["total"] = bore * _world.pit.depth()
		dig["at"] = Vector3(from.x, _world.pit.depth(), from.z)
	else:
		var find: Dictionary = _run.finds[best]
		find["claimed"] = true
		var size: Vector3 = find["size"]
		var ring: float = (size.x + 4.0 * r) * (size.z + 4.0 * r) - size.x * size.z
		dig["total"] = bore * ((find["top"] as float) + size.y) + ring * (size.y + _world.workers.find_headroom) * 1000.0
		dig["at"] = find["at"]
	dig["left"] = dig["total"]
