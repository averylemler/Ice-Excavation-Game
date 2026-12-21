class_name HopperService
extends Node
## Host authority for the Hoppers: catchers beside the pit that Ice Robots
## launch their ice into (Avery: as many as you build, each from a paid
## blueprint). A hopper never sells on its own: with a conveyor line from it
## connected (ConveyorService) it puts its ice on the belts in loads (LINE);
## otherwise it holds it (HOLD) for hauler bears (host_take) or a player (E:
## into your pack). Hoppers stand OUTSIDE the pit's rim. Robots launch into
## the nearest hopper with room; when all are full they stop launching.
## request_* -> _apply_* (host) -> _on_*_applied (every PC). World space.
## Saved as section "hopper", reset by a new pit.
## Must NOT change money; packs only through InventoryService.host_*.

## Every PC: a hopper was built, changed mode or its fill changed.
signal hopper_changed()
## Every PC: a hopper was built or removed (the conveyor lines trace again).
signal layout_changed()

## LINE when a connected conveyor line takes its ice (set by the host), else HOLD.
enum Mode { HOLD, LINE }

@export var config: AutomationConfig

## Built hoppers: {"id": int, "pos": Vector3, "yaw": float, "litres": float, "mode": int}. Every PC.
var hoppers: Array[Dictionary] = []
## The first hopper, for older callers (bear haulers hand ice in there).
var placed: bool = false
var pos: Vector3 = Vector3.ZERO
var yaw: float = 0.0
var mode: int = Mode.HOLD
var litres: float = 0.0

var _terrain: PitTerrain = null
var _pit: PitConfig = null
var _conveyor: ConveyorService = null
var _next_id: int = 1
# Host only.
var _values: Dictionary[int, float] = {}
var _incoming: Array[Dictionary] = []  # {"t", "id", "litres", "value"} flying from robots
var _release_wait: Dictionary[int, float] = {}


## The pit (for the rim) and the lines it feeds. Called by the level.
func setup(terrain: PitTerrain, pit: PitConfig, conveyor: ConveyorService) -> void:
	_terrain = terrain
	_pit = pit
	_conveyor = conveyor


## True if the team bought the hopper.
func has_hopper() -> bool:
	return GameSession.upgrades != null and GameSession.upgrades.is_owned(config.hopper_upgrade)


## Index in `hoppers` of hopper `id`, or -1.
func index_of(id: int) -> int:
	for i: int in hoppers.size():
		if hoppers[i]["id"] == id:
			return i
	return -1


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


## HOST ONLY: a finished blueprint becomes a hopper at `at`, facing `facing`.
func host_build(at: Vector3, facing: float) -> void:
	assert(Net.is_host())
	var list: Array[Dictionary] = hoppers.duplicate(true)
	list.append({"id": _next_id, "pos": at, "yaw": facing, "litres": 0.0, "mode": Mode.HOLD})
	_next_id += 1
	_set_hoppers(list)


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


## Why a yard machine may not stand at `at` (world), or "" if it may: only
## on the snow outside the rim, within reach of the pit. Same on every PC.
func yard_refusal(at: Vector3) -> String:
	var local: Vector3 = _terrain.to_local(at)
	var out: float = PitOutline.distance(_pit, local.x, local.z)
	if out < config.yard_min_from_rim:
		return "Build this beside the pit, on the snow outside the rim."
	if out > config.yard_max_from_rim:
		return "Too far from the pit. Stay within %.0f m of the rim." % config.yard_max_from_rim
	return ""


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
	var sink_key: String = line["sink"]
	var sink: Vector3 = _conveyor.machine_pos(sink_key)
	var at: Vector3 = h["pos"]
	if not AutomationWork.works(at) or not AutomationWork.works(sink):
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
	return {"hoppers": hoppers.duplicate(true), "next_id": _next_id, "values": _values.duplicate()}


## Restores get_snapshot() data (and older saves with one hopper).
func load_snapshot(data: Dictionary) -> void:
	data = AutomationSaves.hopper(data)
	var values: Dictionary = data.get("values", {})
	_values.assign(values)
	var list: Array = data.get("hoppers", [])
	var next_id: int = data.get("next_id", 1)
	_on_hoppers_applied(list, next_id)


## Lines for the debug overlay's "Hopper" panel.
func debug_lines() -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray(["hoppers %s: %d built, %d chunks flying in" % [
		"owned" if has_hopper() else "not bought", hoppers.size(), _incoming.size()]])
	for h: Dictionary in hoppers:
		out.append("  hopper %d at %s: %.0f / %.0f L, %s" % [h["id"], (h["pos"] as Vector3).snapped(Vector3.ONE * 0.1),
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


## HOST ONLY. The only place ice leaves a hopper (by hand, by bear or onto
## its line): up to `amount` L with its share of the value, as (litres, value).
func _apply_take(index: int, amount: float) -> Vector2:
	if index < 0 or index >= hoppers.size():
		return Vector2.ZERO
	var id: int = hoppers[index]["id"]
	var have: float = hoppers[index]["litres"]
	if have <= 0.01:
		return Vector2.ZERO
	var take: float = minf(have, amount)
	var value: float = _values.get(id, 0.0) * take / have
	_values[id] = _values.get(id, 0.0) - value
	var p_mode: int = hoppers[index]["mode"]
	_set_one(id, have - take, p_mode)
	return Vector2(take, value)


## HOST ONLY. Ice lands in hopper `id` (dropped if it is gone).
func _apply_catch(id: int, amount: float, value: float) -> void:
	var index: int = index_of(id)
	if index < 0:
		return
	_values[id] = _values.get(id, 0.0) + value
	var p_mode: int = hoppers[index]["mode"]
	_set_one(id, (hoppers[index]["litres"] as float) + amount, p_mode)


## HOST ONLY. LINE mode: one load goes onto hopper number `index`'s line.
func _apply_release(index: int, line: Dictionary) -> void:
	var taken: Vector2 = _apply_take(index, config.load_litres)  # its mode is already LINE
	_conveyor.host_ride(line, taken.x, taken.y)


func _set_hoppers(list: Array[Dictionary]) -> void:
	_on_hoppers_applied(list, _next_id)
	_on_hoppers_applied_remote.rpc(list, _next_id)


@rpc("authority", "call_remote", "reliable")
func _on_hoppers_applied_remote(list: Array, next_id: int) -> void:
	_on_hoppers_applied(list, next_id)


## Every PC.
func _on_hoppers_applied(list: Array, next_id: int) -> void:
	hoppers.assign(list)
	_next_id = maxi(next_id, 1)
	layout_changed.emit()
	_refresh()


func _set_one(id: int, fill: float, p_mode: int) -> void:
	_on_one_applied(id, fill, p_mode)
	_on_one_applied_remote.rpc(id, fill, p_mode)


@rpc("authority", "call_remote", "reliable")
func _on_one_applied_remote(id: int, fill: float, p_mode: int) -> void:
	_on_one_applied(id, fill, p_mode)


## Every PC.
func _on_one_applied(id: int, fill: float, p_mode: int) -> void:
	var index: int = index_of(id)
	if index < 0:
		return
	hoppers[index]["litres"] = maxf(fill, 0.0)
	hoppers[index]["mode"] = p_mode
	_refresh()


func _refresh() -> void:
	placed = not hoppers.is_empty()
	var first: Dictionary = hoppers[0] if placed else {"pos": Vector3.ZERO, "yaw": 0.0, "mode": Mode.HOLD, "litres": 0.0}
	pos = first["pos"]
	yaw = first["yaw"]
	mode = first["mode"]
	litres = first["litres"]
	hopper_changed.emit()
