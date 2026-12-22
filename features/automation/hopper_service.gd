class_name HopperService
extends HopperList
## Host authority for the Hoppers: catchers beside the pit that Ice Robots
## launch their ice into (Avery: as many as you build, each from a paid
## blueprint). A hopper never sells on its own: with a conveyor line from it
## connected (ConveyorService) it puts its ice on the belts in loads (LINE);
## otherwise it holds it (HOLD) for hauler bears (host_take) or a player (E:
## into your pack). Hoppers stand OUTSIDE the pit's rim. Robots launch into
## the nearest hopper with room; when all are full they stop launching.
## request_* -> _apply_* (host) -> _on_*_applied (every PC). World space.
## The list itself (building, names, sending it) is HopperList. Saved as
## section "hopper", reset by a new pit.
## Must NOT change money; packs only through InventoryService.host_*.

var _conveyor: ConveyorService = null
# Host only.
var _stores: Dictionary[int, IceStore] = {}  # the ice in each hopper, by layer
var _sending: Dictionary[int, int] = {}  # the layer each hopper is putting on its belt
var _incoming: Array[Dictionary] = []  # {"t", "id", "litres", "value"} flying from robots
var _release_wait: Dictionary[int, float] = {}


## The pit (for the rim) and the lines it feeds. Called by the level.
func setup(terrain: PitTerrain, pit: PitConfig, conveyor: ConveyorService) -> void:
	_terrain = terrain
	_pit = pit
	_conveyor = conveyor


## HOST ONLY: litres hopper number `index` can still take (what is flying in counts).
func host_room(index: int = 0) -> float:
	if index < 0 or index >= hoppers.size():
		return 0.0
	var id: int = hoppers[index]["id"]
	var flying: float = 0.0
	for entry: Dictionary in _incoming:
		if entry["id"] == id:
			flying += entry["litres"]
	return config.hopper_capacity - (hoppers[index]["litres"] as float) - flying


## HOST ONLY: the nearest hopper to `from` (world) with room for `amount`
## litres, as an index into `hoppers`, or -1.
func host_target(from: Vector3, amount: float) -> int:
	var best: int = -1
	var best_d: float = INF
	for i: int in hoppers.size():
		var at: Vector3 = hoppers[i]["pos"]
		var d: float = from.distance_to(at)
		if d < best_d and host_room(i) >= amount:
			best = i
			best_d = d
	return best


## HOST ONLY: ice a robot launched lands in hopper number `index` after `seconds`.
func host_catch_later(index: int, amount: float, value: float, seconds: float) -> void:
	assert(Net.is_host())
	_incoming.append({"t": seconds, "id": hoppers[index]["id"], "litres": amount, "value": value})


## HOST ONLY: puts ice straight into the nearest hopper to `near` with room
## (a robot picked up with ice in its bin, a bear's ice). Returns false if
## none has room.
func host_add(amount: float, value: float, near: Vector3 = Vector3.ZERO) -> bool:
	assert(Net.is_host())
	var at: int = host_target(near, amount)
	if at < 0:
		return false
	var id: int = hoppers[at]["id"]
	_apply_catch(id, amount, value)
	return true


## HOST ONLY: a hauler bear tips ice into hopper `id`. Returns false if it
## is gone or has no room.
func host_add_to(id: int, amount: float, value: float) -> bool:
	assert(Net.is_host())
	if host_room(index_of(id)) < amount:
		return false
	_apply_catch(id, amount, value)
	return true


## Asks to tip what hopper `id` holds into the caller's pack (E on it).
func request_take(id: int) -> void:
	if Net.is_host():
		_apply_take_into_pack(Net.local_peer_id(), id)
	else:
		_rpc_take.rpc_id(Net.HOST_PEER_ID, id)


## HOST ONLY: a hauler bear takes up to `amount` litres from hopper number
## `index`. Returns (litres, value).
func host_take(amount: float, index: int = 0) -> Vector2:
	assert(Net.is_host())
	return _apply_take(index, amount)


## True if a connected conveyor line takes hopper number `index`'s ice (haulers leave it).
func feeds_line(index: int = 0) -> bool:
	if index < 0 or index >= hoppers.size() or _conveyor == null:
		return false
	var id: int = hoppers[index]["id"]
	return _conveyor.hopper_connected(id)


func _process(delta: float) -> void:
	if not Net.is_host():
		return
	for i: int in range(_incoming.size() - 1, -1, -1):
		_incoming[i]["t"] -= delta
		if _incoming[i]["t"] <= 0.0:
			var entry: Dictionary = _incoming.pop_at(i)
			var id: int = entry["id"]
			var amount: float = entry["litres"]
			var value: float = entry["value"]
			_apply_catch(id, amount, value)
	for i: int in hoppers.size():
		_tick(i, delta)


## HOST ONLY. Hopper number `index` switches mode and puts loads on its line.
func _tick(index: int, delta: float) -> void:
	var h: Dictionary = hoppers[index]
	var id: int = h["id"]
	var line: Dictionary = _conveyor.line_from("h:%d" % id) if _conveyor != null else AutomationLine.NONE
	var next: int = Mode.LINE if line["connected"] else Mode.HOLD
	var have: float = h["litres"]
	if next != h["mode"]:
		_set_one(id, have, next)
	if have <= 0.01 or next != Mode.LINE or not _conveyor.host_line_room(line):
		return
	if not AutomationWork.works(h["pos"] as Vector3):
		return  # dark at night with no lamp nearby (lighting system)
	_release_wait[id] = _release_wait.get(id, 0.0) - delta
	if _release_wait[id] <= 0.0:
		_release_wait[id] = config.release_seconds
		_apply_release(index, line)


## Every PC, when a new pit is built: no hoppers, nothing flying.
func reset_for_new_pit() -> void:
	_incoming.clear()
	load_snapshot({})


## Save / late-join data (ice in the air is not kept).
func get_snapshot() -> Dictionary:
	return {"hoppers": hoppers.duplicate(true), "next_id": _next_id, "stores": IceStore.save_all(_stores),
		"names": names.get_snapshot()}


## Restores get_snapshot() data (and older saves with one hopper).
func load_snapshot(data: Dictionary) -> void:
	data = AutomationSaves.hopper(data)
	var list: Array = data.get("hoppers", [])
	var saved: Dictionary = data.get("stores", {})
	IceStore.load_all(_stores, saved)
	var values: Dictionary = data.get("values", {})  # saves from before hoppers kept layers apart
	for h: Dictionary in list:
		var held: float = h["litres"]
		if held > 0.0 and not _stores.has(h["id"]):
			_store(h["id"] as int).add(IceLoad.loose(held, values.get(h["id"], held) as float))
	var next_id: int = data.get("next_id", 1)
	_on_hoppers_applied(list, next_id)
	var saved_names: Dictionary = data.get("names", {})
	names.load_snapshot(saved_names)


## Lines for the debug overlay's "Hopper" panel.
func debug_lines() -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray(["hoppers %s: %d built, %d chunks flying in" % [
		"owned" if has_hopper() else "not bought", hoppers.size(), _incoming.size()]])
	for h: Dictionary in hoppers:
		out.append("  #%d \"%s\" at %s: %.0f / %.0f L, %s" % [h["id"], names.name_of(h["id"] as int), (h["pos"] as Vector3).snapped(Vector3.ONE * 0.1),
			h["litres"], config.hopper_capacity, Mode.keys()[h["mode"]]])
	return out


@rpc("any_peer", "call_remote", "reliable")
func _rpc_take(id: int) -> void:
	if Net.is_host():
		_apply_take_into_pack(multiplayer.get_remote_sender_id(), id)


## HOST ONLY. Hopper `id`'s ice goes into `peer_id`'s pack, as much as fits.
func _apply_take_into_pack(peer_id: int, id: int) -> void:
	var index: int = index_of(id)
	var inventory: InventoryService = GameSession.inventory
	var room: float = inventory.get_capacity() - inventory.get_litres(peer_id)
	if index < 0 or (hoppers[index]["litres"] as float) <= 0.01:
		Net.notify_peer(peer_id, "The hopper is empty.")
		return
	if room <= 0.01:
		Net.notify_peer(peer_id, "Your pack is full. Sell it to the polar bear first.")
		return
	var taken: Vector2 = _apply_take(index, room)
	inventory.host_add_ice(peer_id, taken.x, taken.y)


## HOST ONLY. The only place ice leaves a hopper by hand or by
## bear: up to `amount` L with what it is worth, as (litres, value).
func _apply_take(index: int, amount: float) -> Vector2:
	if index < 0 or index >= hoppers.size():
		return Vector2.ZERO
	var id: int = hoppers[index]["id"]
	var taken: Dictionary = _store(id).take(amount)
	_set_one(id, _store(id).litres(), hoppers[index]["mode"] as int)
	return Vector2(taken["litres"] as float, taken["value"] as float)


## HOST ONLY. Ice lands in hopper `id` (dropped if it is gone).
func _apply_catch(id: int, amount: float, value: float) -> void:
	var index: int = index_of(id)
	if index < 0:
		return
	_store(id).add(IceLoad.loose(amount, value))
	_set_one(id, _store(id).litres(), hoppers[index]["mode"] as int)


## HOST ONLY. LINE mode: one load goes onto hopper number `index`'s line, all
## of one layer (it finishes that layer's ice before the next).
func _apply_release(index: int, line: Dictionary) -> void:
	var id: int = hoppers[index]["id"]
	var at: int = _store(id).next_index(_sending.get(id, -1) as int)
	if at < 0:
		return
	var batch: Dictionary = _store(id).take_from(at, config.load_litres)
	_sending[id] = batch["layer"]
	_set_one(id, _store(id).litres(), Mode.LINE)
	_conveyor.host_ride(line, batch)


func _store(id: int) -> IceStore:
	if not _stores.has(id):
		_stores[id] = IceStore.new()
	return _stores[id]
