class_name WorkerArtist
extends Node
## The bear artist (Avery): bought once in the shop, then a job for one bear.
## It stands by an Ice Polisher, takes a block of CLEAR ice (polished from
## deep layers only) and carves it into a sculpture. Up to sculptures_waiting
## finished ones stand behind the polisher; players sell each, or put it up
## along the street in Bearville, where it stays, new pits included. Child
## "Artist" of WorkerService, saved in its section.
## request_* -> _apply_* (host) -> _on_state_applied (every PC). World space.
## Must NOT change money except through EconomyService host_* calls.

## Every PC: a carving started or a sculpture was finished, sold or put up.
signal sculptures_changed()

## "town" of a sculpture still waiting beside the polisher.
const NOT_IN_TOWN: int = -1

## Every sculpture not sold yet: {"id": int, "layer": int, "litres", "value",
## "raw": float (IceLoad), "pos": Vector3 (where it waits), "town": int (its
## spot in Bearville, or NOT_IN_TOWN)}. Every PC.
var sculptures: Array[Dictionary] = []
## The block being carved: {} or an IceLoad with "machine": int (the polisher). Every PC.
var carving: Dictionary = {}

var _workers: WorkerService = null
var _machines: LineMachineService = null
var _pit_centre: Vector3 = Vector3.ZERO
var _next_id: int = 0
var _seconds: float = 0.0  # host: into the block being carved


## The crew, the polishers and the middle of the pit (world; sculptures stand
## on the side away from it). Called by the level.
func setup(workers: WorkerService, machines: LineMachineService, pit_centre: Vector3) -> void:
	_workers = workers
	_machines = machines
	_pit_centre = pit_centre


## The polisher the artist works at: the one its block came from, else the
## first built. {} if there is none.
func polisher() -> Dictionary:
	if not carving.is_empty() and not _machines.machine(carving["machine"] as int).is_empty():
		return _machines.machine(carving["machine"] as int)
	for m: Dictionary in _machines.machines:
		if m["kind"] == LineMachineList.POLISHER:
			return m
	return {}


## Where the artist stands (world), or INF with no polisher built.
func stand_world() -> Vector3:
	var m: Dictionary = polisher()
	return (m["pos"] as Vector3) + _outward(m) * 1.5 if not m.is_empty() else Vector3.INF


## Where the block being carved stands (world), beside the artist.
func block_world() -> Vector3:
	return stand_world() + _outward(polisher()).cross(Vector3.UP) * 1.0


## Sculptures waiting to be sold or put up.
func waiting() -> Array[Dictionary]:
	return sculptures.filter(func(s: Dictionary) -> bool: return s["town"] == NOT_IN_TOWN)


## Sculptures standing in Bearville.
func in_town() -> int:
	return sculptures.size() - waiting().size()


## Sculpture `id`, or {} if it is gone.
func sculpture(id: int) -> Dictionary:
	for s: Dictionary in sculptures:
		if s["id"] == id:
			return s
	return {}


## What the bear shop pays for sculpture `id` right now.
func price_of(id: int) -> int:
	var s: Dictionary = sculpture(id)
	if s.is_empty():
		return 0
	return int(WalletState.sell_value(s["value"] as float, GameSession.economy.get_price_per_litre()).x)


## Asks to sell sculpture `id`.
func request_sell(id: int) -> void:
	if Net.is_host():
		_apply_sell(Net.local_peer_id(), id)
	else:
		_rpc_sell.rpc_id(Net.HOST_PEER_ID, id)


## Asks to put sculpture `id` up in Bearville.
func request_put_up(id: int) -> void:
	if Net.is_host():
		_apply_put_up(Net.local_peer_id(), id)
	else:
		_rpc_put_up.rpc_id(Net.HOST_PEER_ID, id)


## HOST ONLY (cheat): a sculpture of the pit's deepest ice, done at once.
func host_give() -> bool:
	assert(Net.is_host())
	var m: Dictionary = polisher()
	if m.is_empty() or waiting().size() >= _workers.config.sculptures_waiting:
		return false
	var layer: int = IceLoad.layer_count() - 1
	var raw: float = _workers.config.sculpture_litres * GameSession.pit.config.layers[layer].value_multiplier
	carving = IceLoad.make(IceLoad.Form.CLEAR, layer, _workers.config.sculpture_litres, raw, raw)
	carving["machine"] = m["id"]
	_apply_finish()
	return true


func _process(delta: float) -> void:
	if _workers == null or not Net.is_host():
		return
	var at_work: bool = _workers.count_working(WorkerService.Role.ARTIST) > 0
	_machines.artist_at_work = at_work
	if not at_work:
		return
	if carving.is_empty():
		if waiting().size() < _workers.config.sculptures_waiting:
			_apply_start()
	elif AutomationWork.works(stand_world()):
		_seconds += delta
		if _seconds >= _workers.config.sculpt_seconds:
			_apply_finish()


## HOST ONLY. The artist takes a block of clear ice from the first polisher that has one.
func _apply_start() -> void:
	for m: Dictionary in _machines.machines:
		if m["kind"] != LineMachineList.POLISHER or (m["clear"] as float) < _workers.config.sculpture_litres - 0.01:
			continue
		var block: Dictionary = _machines.host_take_clear(m["id"] as int, _workers.config.sculpture_litres)
		if block.is_empty():
			continue
		block["machine"] = m["id"]
		_seconds = 0.0
		_set_state(sculptures, block)
		return


## HOST ONLY. The block is a sculpture now, worth far more than its ice.
func _apply_finish() -> void:
	var list: Array[Dictionary] = sculptures.duplicate(true)
	list.append({"id": _next_id, "layer": carving["layer"], "litres": carving["litres"], "raw": carving["raw"],
		"value": (carving["value"] as float) * _workers.config.sculpture_value_multiplier,
		"pos": _free_place(), "town": NOT_IN_TOWN})
	_next_id += 1
	_seconds = 0.0
	_set_state(list, {})
	for peer: int in Net.get_peers():
		Net.notify_peer(peer, "The bear artist finished a sculpture! Press E on it to sell it or put it up in Bearville.")


## HOST ONLY. The only place a sculpture is sold.
func _apply_sell(peer_id: int, id: int) -> void:
	var s: Dictionary = sculpture(id)
	if s.is_empty() or s["town"] != NOT_IN_TOWN:
		return
	var dollars: int = GameSession.economy.host_sell_ice(s["value"] as float, &"sculpture", s["litres"] as float, IceLoad.rate(s))
	_set_state(sculptures.filter(func(other: Dictionary) -> bool: return other["id"] != id), carving)
	Net.notify_peer(peer_id, "Sculpture sold for %s." % Format.money(dollars))


## HOST ONLY. Sculpture `id` goes to the first free spot in Bearville.
func _apply_put_up(peer_id: int, id: int) -> void:
	var s: Dictionary = sculpture(id)
	if s.is_empty() or s["town"] != NOT_IN_TOWN:
		return
	var spots: Array = range(_workers.config.town_sculptures)
	for other: Dictionary in sculptures:
		spots.erase(other["town"])
	if spots.is_empty():
		Net.notify_peer(peer_id, "Bearville's street is full of sculptures. Sell this one.")
		return
	var list: Array[Dictionary] = sculptures.duplicate(true)
	for other: Dictionary in list:
		if other["id"] == id:
			other["town"] = spots[0]
	_set_state(list, carving)
	Net.notify_peer(peer_id, "The sculpture now stands on the street in Bearville.")


@rpc("any_peer", "call_remote", "reliable")
func _rpc_sell(id: int) -> void:
	if Net.is_host():
		_apply_sell(multiplayer.get_remote_sender_id(), id)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_put_up(id: int) -> void:
	if Net.is_host():
		_apply_put_up(multiplayer.get_remote_sender_id(), id)


## Every PC, when a new pit is built: only the sculptures in Bearville stay.
func reset_for_new_pit() -> void:
	_seconds = 0.0
	_on_state_applied(sculptures.filter(func(s: Dictionary) -> bool: return s["town"] != NOT_IN_TOWN), {})


## Save / late-join data.
func get_snapshot() -> Dictionary:
	return {"sculptures": sculptures.duplicate(true), "carving": carving.duplicate(), "next_id": _next_id, "seconds": _seconds}


## Restores get_snapshot() data ({} in older saves: none).
func load_snapshot(data: Dictionary) -> void:
	_next_id = data.get("next_id", 0)
	_seconds = data.get("seconds", 0.0)
	_on_state_applied((data.get("sculptures", []) as Array).duplicate(true), (data.get("carving", {}) as Dictionary).duplicate())


## Lines for the debug overlay's "Bear artist" panel.
func debug_lines() -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray(["%s, %d waiting, %d in Bearville" % [
		"nothing to carve" if carving.is_empty() else "carving %s, %.0f / %.0f s" % [IceLoad.layer_name(carving["layer"] as int),
			_seconds, _workers.config.sculpt_seconds], waiting().size(), in_town()]])
	for s: Dictionary in waiting():
		out.append("  #%d %s: $%d" % [s["id"], IceLoad.layer_name(s["layer"] as int), price_of(s["id"] as int)])
	return out


func _set_state(list: Array[Dictionary], block: Dictionary) -> void:
	_on_state_applied(list, block)
	_on_state_applied_remote.rpc(list, block)


@rpc("authority", "call_remote", "reliable")
func _on_state_applied_remote(list: Array, block: Dictionary) -> void:
	_on_state_applied(list, block)


## Every PC.
func _on_state_applied(list: Array, block: Dictionary) -> void:
	sculptures.assign(list)
	carving = block
	sculptures_changed.emit()


# The first free place in the row behind the polisher (world).
func _free_place() -> Vector3:
	var m: Dictionary = polisher()
	var out: Vector3 = _outward(m)
	var row: int = _workers.config.sculptures_waiting
	var spot: Vector3 = Vector3.ZERO
	for i: int in row:
		spot = (m["pos"] as Vector3) + out * 3.4 + out.cross(Vector3.UP) * (i - (row - 1) * 0.5) * 1.6
		if waiting().all(func(s: Dictionary) -> bool: return (s["pos"] as Vector3).distance_to(spot) > 0.8):
			break
	return spot


# Flat direction from the pit past polisher `m`.
func _outward(m: Dictionary) -> Vector3:
	var flat: Vector3 = ((m["pos"] as Vector3) - _pit_centre) * Vector3(1, 0, 1) if not m.is_empty() else Vector3.FORWARD
	return flat.normalized() if flat.length() > 0.01 else Vector3.FORWARD
