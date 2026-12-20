class_name WorkerService
extends Node
## Host authority for bear workers hired from Bearville (Avery). Hiring costs
## hire_cost, doubling for each bear you already have, and every bear is paid
## daily_fee per day of play, at sunrise (DayNightService; a bear that
## can't be paid stops until the next pay day). Right-click a bear to give it a role:
## - DIGGER: picks the nearest free sector of the pit and bores it like an
##   Ice Robot (slower, wider, the same ice shell around finds), hauling its
##   ice to the hopper, or straight to the store without one.
## - HAULER: carries ice out of the fullest robot bin to the hopper or store.
## - OPERATOR: runs the conveyor line: blocks sell for more.
## - ARTIST: coming later. IDLE bears wait at camp.
## Bears stand at their work spot (no walking around, so many bears stay cheap).
## request_* -> _apply_* (host) -> _on_bears_applied (every PC). Saved as
## section "workers", reset by a new pit (bears go back to IDLE).
## Must NOT change money except through EconomyService host_* calls.

## Every PC: the bear list changed.
signal bears_changed()

enum Role { IDLE, DIGGER, HAULER, OPERATOR, ARTIST }
const ROLE_NAMES: PackedStringArray = ["Idle", "Digger", "Hauler", "Conveyor operator", "Artist (coming later)"]

@export var config: WorkerConfig

## Each: {"role": int, "spot": Vector2 (pit x, z, diggers), "top": float,
## "dig_y": float, "done": bool, "unpaid": bool, "outfit": int}.
var bears: Array[Dictionary] = []
## Host: seconds until the next pay day.
var day_left: float = 0.0

var _clock: DayNightService = null
var _terrain: PitTerrain = null
var _pit: PitConfig = null
var _robots: RobotService = null
var _hopper: HopperService = null
var _conveyor: ConveyorService = null
var _progress: Array[float] = []  # host, per bear
var _haul_wait: Array[float] = []  # host, per bear


## The pit and the machines bears work with. Called by the level.
func setup(terrain: PitTerrain, pit: PitConfig, robots: RobotService, hopper: HopperService, conveyor: ConveyorService) -> void:
	_terrain = terrain
	_pit = pit
	_robots = robots
	_hopper = hopper
	_conveyor = conveyor
	day_left = config.day_seconds


## Igloos built in Bearville so far (hiring waits for config.igloos_needed).
func igloos_built() -> int:
	return GameSession.village.count_built(config.igloo_kinds) if GameSession.village != null else 0


## True once Bearville has enough igloos for bears to come and work.
func hire_unlocked() -> bool:
	return igloos_built() >= config.igloos_needed


## What the next bear costs to hire.
func next_cost() -> int:
	return roundi(config.hire_cost * pow(config.cost_growth, bears.size()) * _upgrade(StatIds.BEAR_HIRE_COST, 1.0))


## Each bear's daily wage, with Bearville upgrades (StatIds.BEAR_WAGE).
func wage() -> int:
	return roundi(config.daily_fee * _upgrade(StatIds.BEAR_WAGE, 1.0))


## Bears with this role right now.
func count_role(role: int) -> int:
	var count: int = 0
	for bear: Dictionary in bears:
		if _int(bear, "role") == role:
			count += 1
	return count


## World position of bear `index`'s dig spot (the bottom of its bore). Every PC.
func dig_world(index: int) -> Vector3:
	var spot: Vector2 = bears[index]["spot"]
	var dig_y: float = bears[index]["dig_y"]
	return _terrain.to_global(Vector3(spot.x, dig_y, spot.y))


## Asks to hire one more bear (the host checks money and depth).
func request_hire() -> void:
	if Net.is_host():
		_apply_hire(Net.local_peer_id())
	else:
		_rpc_hire.rpc_id(Net.HOST_PEER_ID)


## Asks to give bear `index` a role (Role).
func request_assign(index: int, role: int) -> void:
	if Net.is_host():
		_apply_assign(Net.local_peer_id(), index, role)
	else:
		_rpc_assign.rpc_id(Net.HOST_PEER_ID, index, role)


## Asks to send bear `index` home to Bearville.
func request_dismiss(index: int) -> void:
	if Net.is_host():
		_apply_dismiss(index)
	else:
		_rpc_dismiss.rpc_id(Net.HOST_PEER_ID, index)


func _process(delta: float) -> void:
	_follow_clock()
	if not Net.is_host() or _terrain == null or bears.is_empty():
		return
	if _clock != null:
		day_left = _clock.seconds_to_sunrise()  # paid in _on_sunrise
	else:
		day_left -= delta
		if day_left <= 0.0:
			day_left = config.day_seconds
			_apply_pay_day()
	for i: int in bears.size():
		var unpaid: bool = bears[i]["unpaid"]
		if unpaid:
			continue
		match _role_of(i):
			Role.DIGGER:
				_apply_dig(i, delta)
			Role.HAULER:
				_haul_wait[i] -= delta
				if _haul_wait[i] <= 0.0:
					_haul_wait[i] = config.haul_seconds
					_apply_haul()


# Pay day is sunrise once the level has a day and night clock (Avery: a
# day is 12 minutes of day and 12 of night); without one, every day_seconds.
func _follow_clock() -> void:
	if _clock == null and GameSession.day_night != null:
		_clock = GameSession.day_night
		_clock.day_started.connect(_on_sunrise)


func _on_sunrise(_day: int, fresh: bool) -> void:
	if fresh and Net.is_host() and _terrain != null and not bears.is_empty():
		_apply_pay_day()


## Every PC, when a new pit is built: every bear back to IDLE at camp.
func reset_for_new_pit() -> void:
	var list: Array[Dictionary] = []
	for bear: Dictionary in bears:
		list.append(_bear(Role.IDLE, _int(bear, "outfit")))
	_on_bears_applied(list)


## Save / late-join data.
func get_snapshot() -> Dictionary:
	return {"bears": bears.duplicate(true), "day_left": day_left}


## Restores get_snapshot() data.
func load_snapshot(data: Dictionary) -> void:
	day_left = data.get("day_left", config.day_seconds)
	var list: Array = data.get("bears", [])
	_on_bears_applied(list)


## Lines for the debug overlay's "Bear workers" panel.
func debug_lines() -> PackedStringArray:
	var lines: PackedStringArray = PackedStringArray(["bears %d / %d, next hire %s, pay day in %.0f s ($%d)" % [
		bears.size(), config.max_bears, Format.money(next_cost()), day_left, wage() * bears.size()],
		"igloos in Bearville %d / %d needed to hire" % [igloos_built(), config.igloos_needed]])
	for i: int in bears.size():
		var bear: Dictionary = bears[i]
		var unpaid: bool = bear["unpaid"]
		var dig_y: float = bear["dig_y"]
		lines.append("#%d %s%s%s" % [i, ROLE_NAMES[_int(bear, "role")], " UNPAID" if unpaid else "",
			(" %.1f m deep" % (_terrain.surface_y() - dig_y)) if _int(bear, "role") == Role.DIGGER else ""])
	return lines


@rpc("any_peer", "call_remote", "reliable")
func _rpc_hire() -> void:
	if Net.is_host():
		_apply_hire(multiplayer.get_remote_sender_id())


@rpc("any_peer", "call_remote", "reliable")
func _rpc_assign(index: int, role: int) -> void:
	if Net.is_host():
		_apply_assign(multiplayer.get_remote_sender_id(), index, role)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_dismiss(index: int) -> void:
	if Net.is_host():
		_apply_dismiss(index)


## HOST ONLY.
func _apply_hire(peer_id: int) -> void:
	if not hire_unlocked():
		Net.notify_peer(peer_id, "Bears only come once %d igloos stand in Bearville (%d built)." % [
				config.igloos_needed, igloos_built()])
		return
	if bears.size() >= config.max_bears:
		Net.notify_peer(peer_id, "You have all %d bears Bearville can spare." % config.max_bears)
		return
	var cost: int = next_cost()
	if not GameSession.economy.host_try_spend(cost, &"hire_bear"):
		Net.notify_peer(peer_id, "Hiring a bear costs %s." % Format.money(cost))
		return
	var list: Array[Dictionary] = bears.duplicate(true)
	list.append(_bear(Role.IDLE, list.size() % 4))
	_set_bears(list)
	Net.notify_peer(peer_id, "A bear from Bearville joined the crew ($%d a day). Right-click it to give it a job." % wage())


## HOST ONLY.
func _apply_assign(peer_id: int, index: int, role: int) -> void:
	if index < 0 or index >= bears.size() or role < 0 or role > Role.ARTIST:
		return
	if role == Role.ARTIST:
		Net.notify_peer(peer_id, "The bear artist is coming in a later update.")
		return
	if role == Role.OPERATOR and count_role(Role.OPERATOR) >= config.max_operators and _role_of(index) != Role.OPERATOR:
		Net.notify_peer(peer_id, "The line only needs %d operators." % config.max_operators)
		return
	var bear: Dictionary = _bear(role, _int(bears[index], "outfit"))
	if role == Role.DIGGER:
		var spot: Vector2 = _pick_sector(index)
		if spot == Vector2.INF:
			Net.notify_peer(peer_id, "No free sector left to dig.")
			return
		bear["spot"] = spot
		bear["top"] = RobotBore.start_y(_terrain, spot)
		bear["dig_y"] = bear["top"]
	var list: Array[Dictionary] = bears.duplicate(true)
	list[index] = bear
	_set_bears(list)
	Net.notify_peer(peer_id, "Bear %d is now: %s." % [index + 1, ROLE_NAMES[role]])


## HOST ONLY.
func _apply_dismiss(index: int) -> void:
	if index < 0 or index >= bears.size():
		return
	var list: Array[Dictionary] = bears.duplicate(true)
	list.remove_at(index)
	_set_bears(list)


## HOST ONLY. Every bear is paid; one that can't be paid stops until the next day.
func _apply_pay_day() -> void:
	var list: Array[Dictionary] = bears.duplicate(true)
	var short: int = 0
	for bear: Dictionary in list:
		var paid: bool = GameSession.economy.host_try_spend(wage(), &"bear_wage")
		bear["unpaid"] = not paid
		if not paid:
			short += 1
	_set_bears(list)
	if short > 0:
		for peer: int in Net.get_peers():
			Net.notify_peer(peer, "%d bear%s could not be paid and stopped working until the next pay day." % [short, "" if short == 1 else "s"])


## HOST ONLY. Digger `index` works for `delta` seconds; a bite when enough is done.
func _apply_dig(index: int, delta: float) -> void:
	var bear: Dictionary = bears[index]
	var done: bool = bear["done"]
	if done:
		return
	var dig: AutomationConfig = config.dig
	var dig_y: float = bear["dig_y"]
	var layer: PitLayer = _pit.layers[_terrain.layer_index_at(dig_y - dig.bite_depth * 0.5)]
	_progress[index] += RobotBore.rate(dig, layer.value_multiplier) * delta * _upgrade(StatIds.BEAR_DIG_SPEED, 1.0)
	if _progress[index] < RobotBore.bite_litres(dig):
		return
	_progress[index] = 0.0
	var result: IceCarveResult = GameSession.ice.host_machine_carve(RobotBore.bite_op(dig, bear["spot"] as Vector2, dig_y))
	_deliver(result.total_litres(), result.value_litres)
	var list: Array[Dictionary] = bears.duplicate(true)
	list[index]["dig_y"] = dig_y - dig.bite_depth
	list[index]["done"] = dig_y - dig.bite_depth * 2.0 < RobotBore.bottom_y(_pit, dig)
	_set_bears(list)


## HOST ONLY. A hauler empties part of the fullest robot bin.
func _apply_haul() -> void:
	var taken: Vector2 = _robots.host_take_from_fullest_bin(_upgrade(StatIds.BEAR_HAUL, config.haul_litres))
	_deliver(taken.x, taken.y)


# Bears carry ice to the hopper, or sell it at the store when there is none
# (or it is full).
func _deliver(amount: float, value: float) -> void:
	if amount <= 0.01:
		return
	if _hopper.placed and _hopper.host_room() >= amount:
		_hopper.host_add(amount, value)
	else:
		GameSession.economy.host_sell_ice(value, &"bear_haul", amount)


# Nearest free sector to the camp for bear `index` (WorkerSectors), clear of
# robots and other diggers. Vector2.INF if none.
func _pick_sector(index: int) -> Vector2:
	var others: Array[Vector2] = []
	for robot: Dictionary in _robots.robots:
		others.append(robot["spot"])
	for i: int in bears.size():
		if i != index and _role_of(i) == Role.DIGGER:
			others.append(bears[i]["spot"])
	return WorkerSectors.nearest_free(_pit, config.dig, _terrain, others, config.sector_step)


func _int(data: Dictionary, key: String) -> int:
	var value: int = data[key]
	return value


func _role_of(index: int) -> int:
	return _int(bears[index], "role")


func _bear(role: int, outfit: int) -> Dictionary:
	return {"role": role, "spot": Vector2.ZERO, "top": 0.0, "dig_y": 0.0, "done": false, "unpaid": false, "outfit": outfit}


func _set_bears(list: Array[Dictionary]) -> void:
	_on_bears_applied(list)
	_on_bears_applied_remote.rpc(list)


@rpc("authority", "call_remote", "reliable")
func _on_bears_applied_remote(list: Array) -> void:
	_on_bears_applied(list)


## Every PC. Operators raise the blocks' price on the conveyor line.
func _on_bears_applied(list: Array) -> void:
	bears.assign(list)
	_progress.resize(bears.size())
	_haul_wait.resize(bears.size())
	if _conveyor != null:
		_conveyor.extra_multiplier = config.operator_bonus * mini(count_role(Role.OPERATOR), config.max_operators)
	bears_changed.emit()


# A stat after tech tree upgrades (Bears and Bearville), or `base` without them.
func _upgrade(stat: StringName, base: float) -> float:
	return GameSession.upgrades.get_stat(stat, base) if GameSession.upgrades != null else base
