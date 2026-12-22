class_name WorkerCrew
extends Node
## The crew half of WorkerService (split to keep scripts short): the bear
## list, hiring (hire_cost, doubling for each bear you already have, once
## Bearville has igloos_needed igloos), wages (daily_fee at every sunrise of
## DayNightService; a bear that can't be paid stops until the next pay day),
## roles and sending bears home, and sending the list to every PC.
## request_* -> _apply_* (host) -> _on_bears_applied (every PC).
## Also diggers' piles of ice waiting for haulers. WorkerService adds the work itself. Must NOT change money except through
## EconomyService host_* calls.

## Every PC: the bear list changed.
signal bears_changed()

enum Role { IDLE, DIGGER, HAULER, OPERATOR, ARTIST }
const ROLE_NAMES: PackedStringArray = ["Idle", "Digger", "Hauler", "Conveyor operator", "Artist"]

@export var config: WorkerConfig

## Each: {"role": int, "spot": Vector2 (pit x, z, diggers), "top": float,
## "dig_y": float, "done": bool, "unpaid": bool, "outfit": int, "marked":
## bool (digging a player's mark), "pile": float, "pile_value": float (ice
## waiting for a hauler), "beam": bool (stood its support beam), "hopper_id":
## int (the hopper a hauler brings its ice to, NO_HOPPER: the bear shop)}.
var bears: Array[Dictionary] = []
## Host: seconds until the next pay day.
var day_left: float = 0.0



## Igloos built in Bearville so far (hiring waits for config.igloos_needed).
func igloos_built() -> int:
	return GameSession.village.count_built(config.igloo_kinds) if GameSession.village != null else 0


## True once Bearville has enough igloos for bears to come and work.
func hire_unlocked() -> bool:
	return igloos_built() >= config.igloos_needed


## What the next bear costs to hire.
func next_cost() -> int:
	return roundi(config.hire_cost * pow(config.cost_growth, bears.size()) * upgrade(StatIds.BEAR_HIRE_COST, 1.0))


## Each bear's daily wage, with Bearville upgrades (StatIds.BEAR_WAGE).
func wage() -> int:
	return roundi(config.daily_fee * upgrade(StatIds.BEAR_WAGE, 1.0))


## A stat after tech tree upgrades (Bears and Bearville), or `base` without them.
func upgrade(stat: StringName, base: float) -> float:
	return GameSession.stat(stat, base)


## Bears with this role right now.
func count_role(role: int) -> int:
	var count: int = 0
	for bear: Dictionary in bears:
		if _int(bear, "role") == role:
			count += 1
	return count


## Bears with this role that are paid and working.
func count_working(role: int) -> int:
	var count: int = 0
	for bear: Dictionary in bears:
		if _int(bear, "role") == role and not bear["unpaid"]:
			count += 1
	return count


## Why bear `index` can't be the artist, or "" if it can. Every PC.
func artist_refusal(index: int) -> String:
	if not GameSession.owns(config.artist_upgrade):
		return "Buy the Bear Artist in the tool shop first."
	if _role_of(index) != Role.ARTIST and count_role(Role.ARTIST) >= config.max_artists:
		return "You already have a bear artist."
	return ""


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


## Asks hauler `index` to bring its ice to hopper `hopper_id`, or to the bear
## shop (HopperNames.NO_HOPPER, the default).
func request_haul_to(index: int, hopper_id: int) -> void:
	if Net.is_host():
		_apply_haul_to(Net.local_peer_id(), index, hopper_id)
	else:
		_rpc_haul_to.rpc_id(Net.HOST_PEER_ID, index, hopper_id)


## Asks to send bear `index` home to Bearville.
func request_dismiss(index: int) -> void:
	if Net.is_host():
		_apply_dismiss(index)
	else:
		_rpc_dismiss.rpc_id(Net.HOST_PEER_ID, index)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_hire() -> void:
	if Net.is_host():
		_apply_hire(multiplayer.get_remote_sender_id())


@rpc("any_peer", "call_remote", "reliable")
func _rpc_assign(index: int, role: int) -> void:
	if Net.is_host():
		_apply_assign(multiplayer.get_remote_sender_id(), index, role)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_haul_to(index: int, hopper_id: int) -> void:
	if Net.is_host():
		_apply_haul_to(multiplayer.get_remote_sender_id(), index, hopper_id)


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
		var why: String = artist_refusal(index)
		if why != "":
			Net.notify_peer(peer_id, why)
			return
	if role == Role.OPERATOR and count_role(Role.OPERATOR) >= config.max_operators and _role_of(index) != Role.OPERATOR:
		Net.notify_peer(peer_id, "The line only needs %d operators." % config.max_operators)
		return
	var bear: Dictionary = _bear(role, _int(bears[index], "outfit"))
	bear["hopper_id"] = bears[index]["hopper_id"]  # the player's pick outlives a change of job
	if role == Role.DIGGER and not _start_bore(bear, index):
		Net.notify_peer(peer_id, "No free sector left to dig.")
		return
	var list: Array[Dictionary] = bears.duplicate(true)
	list[index] = bear
	_set_bears(list)
	Net.notify_peer(peer_id, "Bear %d is now: %s." % [index + 1, ROLE_NAMES[role]])


## HOST ONLY. Where hauler `index` takes its ice (Avery: the player picks
## the shop or one of the hoppers).
func _apply_haul_to(peer_id: int, index: int, hopper_id: int) -> void:
	if index < 0 or index >= bears.size():
		return
	var to_shop: bool = hopper_id == HopperNames.NO_HOPPER
	if not to_shop and (GameSession.hopper == null or GameSession.hopper.index_of(hopper_id) < 0):
		Net.notify_peer(peer_id, "That hopper isn't there any more.")
		return
	var list: Array[Dictionary] = bears.duplicate(true)
	list[index]["hopper_id"] = hopper_id
	_set_bears(list)
	Net.notify_peer(peer_id, "Bear %d now brings its ice to %s." % [index + 1,
			"the bear shop" if to_shop else GameSession.hopper.names.name_of(hopper_id)])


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


func _int(data: Dictionary, key: String) -> int:
	var value: int = data[key]
	return value


func _role_of(index: int) -> int:
	return _int(bears[index], "role")


func _bear(role: int, outfit: int) -> Dictionary:
	return {"role": role, "spot": Vector2.ZERO, "top": 0.0, "dig_y": 0.0, "done": false, "unpaid": false, "outfit": outfit,
		"marked": false, "pile": 0.0, "pile_value": 0.0, "beam": false, "hopper_id": HopperNames.NO_HOPPER}


func _set_bears(list: Array[Dictionary]) -> void:
	_on_bears_applied(list)
	_on_bears_applied_remote.rpc(list)


@rpc("authority", "call_remote", "reliable")
func _on_bears_applied_remote(list: Array) -> void:
	_on_bears_applied(list)


## Every PC. Operators raise the blocks' price on the conveyor line.
func _on_bears_applied(list: Array) -> void:
	bears.assign(list)
	_after_bears_applied()
	bears_changed.emit()


## True if digger `index` waits for a hauler: one is at work and its pile is full.
func pile_full(index: int) -> bool:
	var pile: float = bears[index]["pile"]
	return count_working(Role.HAULER) > 0 and pile >= config.pile_litres


## HOST ONLY. Ice digger `index` just cut: onto its pile for the haulers, or
## carried off by the bear itself when no hauler works.
func host_bite_ice(index: int, litres: float, value: float) -> void:
	assert(Net.is_host())
	var list: Array[Dictionary] = bears.duplicate(true)
	_apply_bite_ice(list[index], litres, value)
	_set_bears(list)


## HOST ONLY. The only place a digger's pile grows: `bear` (a copy in the
## list about to be sent) gets the ice, or with no hauler at work carries it
## and its pile off itself.
func _apply_bite_ice(bear: Dictionary, litres: float, value: float) -> void:
	var pile: float = bear["pile"]
	var pile_value: float = bear["pile_value"]
	if count_working(Role.HAULER) > 0:
		bear["pile"] = pile + litres
		bear["pile_value"] = pile_value + value
		return
	_deliver(pile + litres, pile_value + value)
	bear["pile"] = 0.0
	bear["pile_value"] = 0.0


# A digger with no hauler carries its ice to the hopper itself, or sells it
# at the store when there is none (or it is full).
func _deliver(amount: float, value: float) -> void:
	if amount <= 0.01:
		return
	if GameSession.hopper == null or not GameSession.hopper.placed or not GameSession.hopper.host_add(amount, value):
		GameSession.economy.host_sell_ice(value, &"bear_haul", amount)


## HOST ONLY: a hauler picks up to `amount` litres from digger `index`'s
## pile. Returns (litres, value).
func host_take_pile(index: int, amount: float) -> Vector2:
	assert(Net.is_host())
	if index < 0 or index >= bears.size() or _role_of(index) != Role.DIGGER:
		return Vector2.ZERO
	return _apply_take_pile(index, amount)


## HOST ONLY. The only place a digger's pile shrinks (a hauler picked it up).
func _apply_take_pile(index: int, amount: float) -> Vector2:
	var pile: float = bears[index]["pile"]
	if pile <= 0.01:
		return Vector2.ZERO
	var value: float = bears[index]["pile_value"]
	var take: float = minf(pile, amount)
	var taken_value: float = value * take / pile
	var list: Array[Dictionary] = bears.duplicate(true)
	list[index]["pile"] = pile - take
	list[index]["pile_value"] = value - taken_value
	_set_bears(list)
	return Vector2(take, taken_value)


# Host: points `bear` (bear `index`, just made a digger) at its bore. False
# if it has nowhere to dig. WorkerService fills this in.
func _start_bore(_bear: Dictionary, _index: int) -> bool:
	return false


# Every PC, after a new bear list arrived. WorkerService fills this in.
func _after_bears_applied() -> void:
	pass
