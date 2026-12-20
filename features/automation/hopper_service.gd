class_name HopperService
extends Node
## Host authority for the Hopper: the catcher beside the pit that Ice Robots
## launch their ice into (Avery). It never sells on its own (Avery: ice gets
## to the store by belt, by hauler bear or by the player): with a conveyor
## line connected (to the Block Compactor or the bear shop, ConveyorService)
## it puts its ice on the belts in loads (LINE); otherwise it holds it (HOLD)
## for hauler bears (host_take) or a player (E: into your pack). It stands
## OUTSIDE the pit's rim. When it is full the robots stop launching.
## request_* -> _apply_* (host) -> _on_*_applied (every PC). World space.
## Saved as section "hopper", reset by a new pit.
## Must NOT change money; packs only through InventoryService.host_*.

## Every PC: the hopper moved, changed mode or its fill changed.
signal hopper_changed()

## LINE when a connected conveyor line takes its ice (set by the host each
## time the hopper changes), else HOLD.
enum Mode { HOLD, LINE }

@export var config: AutomationConfig

var placed: bool = false
var pos: Vector3 = Vector3.ZERO
var yaw: float = 0.0
var mode: int = Mode.HOLD
var litres: float = 0.0

var _terrain: PitTerrain = null
var _pit: PitConfig = null
var _conveyor: ConveyorService = null
# Host only.
var _value: float = 0.0
var _incoming: Array[Dictionary] = []  # {"t", "litres", "value"} flying from robots
var _release_wait: float = 0.0


## The pit (for the rim) and the line it feeds. Called by the level.
func setup(terrain: PitTerrain, pit: PitConfig, conveyor: ConveyorService) -> void:
	_terrain = terrain
	_pit = pit
	_conveyor = conveyor


## True if the team bought the hopper.
func has_hopper() -> bool:
	return GameSession.upgrades != null and GameSession.upgrades.is_owned(config.hopper_upgrade)


## HOST ONLY: litres the hopper can still take (what is flying in counts).
func host_room() -> float:
	if not placed:
		return 0.0
	var flying: float = 0.0
	for entry: Dictionary in _incoming:
		flying += entry["litres"]
	return config.hopper_capacity - litres - flying


## HOST ONLY: ice a robot launched lands in the hopper after `seconds`.
## Called from RobotService._apply_launch.
func host_catch_later(amount: float, value: float, seconds: float) -> void:
	assert(Net.is_host())
	_incoming.append({"t": seconds, "litres": amount, "value": value})


## HOST ONLY: puts ice straight in (a robot picked up with ice in its bin).
func host_add(amount: float, value: float) -> void:
	assert(Net.is_host())
	_apply_catch(amount, value)


## Asks to stand the hopper at `at` (world, on the ground), facing `facing`. Moves it if placed.
func request_place(at: Vector3, facing: float) -> void:
	if Net.is_host():
		_apply_place(Net.local_peer_id(), at, facing)
	else:
		_rpc_place.rpc_id(Net.HOST_PEER_ID, at, facing)


## Asks to tip what the hopper holds into the caller's pack (E on it).
func request_take() -> void:
	if Net.is_host():
		_apply_take_into_pack(Net.local_peer_id())
	else:
		_rpc_take.rpc_id(Net.HOST_PEER_ID)


## HOST ONLY: a hauler bear takes up to `amount` litres. Returns (litres, value).
func host_take(amount: float) -> Vector2:
	assert(Net.is_host())
	return _apply_take(amount)


## True if a connected conveyor line takes the hopper's ice (haulers leave it).
func feeds_line() -> bool:
	return _conveyor != null and _conveyor.is_connected_to(self)


## Why automation may not stand at `at` (world), or "" if it may: only on
## the snow outside the rim, within reach of the pit. Same on every PC.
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
			var amount: float = entry["litres"]
			var value: float = entry["value"]
			_apply_catch(amount, value)
	var next: int = Mode.LINE if placed and feeds_line() else Mode.HOLD
	if next != mode:
		_set_hopper(placed, pos, yaw, next, litres)
	if not placed or litres <= 0.01:
		return
	if mode == Mode.LINE and _conveyor.host_line_room():
		_release_wait -= delta
		if _release_wait <= 0.0:
			_release_wait = config.release_seconds
			_apply_release()


## Every PC, when a new pit is built: not placed, empty, nothing flying.
func reset_for_new_pit() -> void:
	_incoming.clear()
	load_snapshot({})


## Save / late-join data (ice in the air is not kept).
func get_snapshot() -> Dictionary:
	return {"placed": placed, "pos": pos, "yaw": yaw, "mode": mode, "litres": litres, "value": _value}


## Restores get_snapshot() data.
func load_snapshot(data: Dictionary) -> void:
	_value = data.get("value", 0.0)
	var p_placed: bool = data.get("placed", false)
	var p_pos: Vector3 = data.get("pos", Vector3.ZERO)
	var p_yaw: float = data.get("yaw", 0.0)
	var p_mode: int = data.get("mode", Mode.HOLD)
	var p_litres: float = data.get("litres", 0.0)
	_on_hopper_applied(p_placed, p_pos, p_yaw, p_mode, p_litres)


## Lines for the debug overlay's "Hopper" panel.
func debug_lines() -> PackedStringArray:
	return PackedStringArray([
		"hopper %s %s" % ["owned" if has_hopper() else "not bought",
			("at %s" % pos.snapped(Vector3.ONE * 0.1)) if placed else "(not placed)"],
		"holds %.0f / %.0f L, mode %s, %d chunks flying in" % [litres, config.hopper_capacity, Mode.keys()[mode], _incoming.size()],
	])


@rpc("any_peer", "call_remote", "reliable")
func _rpc_place(at: Vector3, facing: float) -> void:
	if Net.is_host():
		_apply_place(multiplayer.get_remote_sender_id(), at, facing)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_take() -> void:
	if Net.is_host():
		_apply_take_into_pack(multiplayer.get_remote_sender_id())


## HOST ONLY.
func _apply_place(peer_id: int, at: Vector3, facing: float) -> void:
	if not has_hopper():
		Net.notify_peer(peer_id, "Buy the Hopper in the shop first (it needs an Ice Robot).")
		return
	var why: String = yard_refusal(at)
	if why != "":
		Net.notify_peer(peer_id, why)
		return
	if not placed:
		Net.notify_peer(peer_id, "Hopper set up. Robots launch their ice into it. Hauler bears or a conveyor line take it to the store, or press E to fill your pack.")
	_set_hopper(true, at, facing, mode, litres)


## HOST ONLY. The hopper's ice goes into `peer_id`'s pack, as much as fits.
func _apply_take_into_pack(peer_id: int) -> void:
	var inventory: InventoryService = GameSession.inventory
	var room: float = inventory.get_capacity() - inventory.get_litres(peer_id)
	if litres <= 0.01:
		Net.notify_peer(peer_id, "The hopper is empty.")
		return
	if room <= 0.01:
		Net.notify_peer(peer_id, "Your pack is full. Sell it to the polar bear first.")
		return
	var taken: Vector2 = _apply_take(room)
	inventory.host_add_ice(peer_id, taken.x, taken.y)


## HOST ONLY. The only place ice leaves the hopper by hand or by bear.
func _apply_take(amount: float) -> Vector2:
	if litres <= 0.01:
		return Vector2.ZERO
	var take: float = minf(litres, amount)
	var value: float = _value * take / litres
	_value -= value
	_set_hopper(placed, pos, yaw, mode, litres - take)
	return Vector2(take, value)


## HOST ONLY. Ice that flew in lands.
func _apply_catch(amount: float, value: float) -> void:
	_value += value
	_set_hopper(placed, pos, yaw, mode, litres + amount)


## HOST ONLY. LINE mode: one load goes onto the belts.
func _apply_release() -> void:
	var amount: float = minf(litres, config.load_litres)
	var value: float = _value * amount / litres
	_value -= value
	_conveyor.host_ride(amount, value)
	_set_hopper(placed, pos, yaw, mode, litres - amount)


func _set_hopper(p_placed: bool, p_pos: Vector3, p_yaw: float, p_mode: int, p_litres: float) -> void:
	_on_hopper_applied(p_placed, p_pos, p_yaw, p_mode, p_litres)
	_on_hopper_applied_remote.rpc(p_placed, p_pos, p_yaw, p_mode, p_litres)


@rpc("authority", "call_remote", "reliable")
func _on_hopper_applied_remote(p_placed: bool, p_pos: Vector3, p_yaw: float, p_mode: int, p_litres: float) -> void:
	_on_hopper_applied(p_placed, p_pos, p_yaw, p_mode, p_litres)


## Every PC.
func _on_hopper_applied(p_placed: bool, p_pos: Vector3, p_yaw: float, p_mode: int, p_litres: float) -> void:
	placed = p_placed
	pos = p_pos
	yaw = p_yaw
	mode = p_mode
	litres = maxf(p_litres, 0.0)
	hopper_changed.emit()
