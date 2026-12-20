class_name ConveyorService
extends Node
## Host authority for the conveyor line beside the pit: belts the team lays
## anywhere on the snow outside the rim (free placement, Avery), and the Block
## Compactor at the end. Belts whose ends meet make one line
## (AutomationLine.trace); when it runs from the Hopper to the compactor, the
## hopper's loads ride it and the compactor presses them into ice blocks that
## sell for block_value_multiplier times as much.
## request_* -> _apply_* (host) -> _on_*_applied (every PC). World space.
## Saved as section "conveyor", reset by a new pit.
## Must NOT change money except through EconomyService.host_sell_ice.

## Every PC: belts or the compactor changed (the line was traced again).
signal line_changed()
## Every PC: the compactor's fill changed.
signal compactor_filled(litres: float)
## Every PC: a load of `amount` litres starts riding the line for `seconds`.
signal load_released(amount: float, seconds: float)
## Every PC: the compactor pressed a block that sold for `dollars`.
signal block_pressed(dollars: int)

@export var config: AutomationConfig

## Belts: {"a": Vector3, "b": Vector3} (world); ice rides from a to b.
var belts: Array[Dictionary] = []
var compactor_placed: bool = false
var compactor_pos: Vector3 = Vector3.ZERO
var compactor_yaw: float = 0.0
var compactor_litres: float = 0.0
## The line from the hopper (AutomationLine.trace). Every PC.
var line: Dictionary = {"points": PackedVector3Array(), "belts": [], "connected": false, "length": 0.0}
## Added to block_value_multiplier (bears running the line; set by WorkerService).
var extra_multiplier: float = 0.0
## Host: dollars the blocks sold for this session (debug).
var block_dollars: int = 0
var blocks_pressed: int = 0

var _hopper: HopperService = null
# Host only.
var _compactor_value: float = 0.0
var _riding: Array[Dictionary] = []  # {"t", "litres", "value"}


## The hopper the line starts at (its position and its yard rule). Called by the level.
func setup(hopper: HopperService) -> void:
	_hopper = hopper
	hopper.hopper_changed.connect(_retrace)


## True if the team bought the conveyor belts and Block Compactor.
func has_line() -> bool:
	return GameSession.upgrades != null and GameSession.upgrades.is_owned(config.line_upgrade)


## True if a line of belts runs from `hopper` to a placed compactor.
func is_connected_to(hopper: HopperService) -> bool:
	var connected: bool = line["connected"]
	return hopper == _hopper and compactor_placed and connected


## HOST ONLY: a load of ice from the hopper starts riding the line. Called
## from HopperService._apply_release.
func host_ride(amount: float, value: float) -> void:
	assert(Net.is_host())
	var length: float = line["length"]
	var seconds: float = length / maxf(config.belt_speed, 0.1)
	_riding.append({"t": seconds, "litres": amount, "value": value})
	load_released.emit(amount, seconds)
	_on_load_remote.rpc(amount, seconds)


## Asks to lay a belt from a to b (world, on the ground). The ends snap to
## nearby belt ends.
func request_place_belt(a: Vector3, b: Vector3) -> void:
	if Net.is_host():
		_apply_place_belt(Net.local_peer_id(), a, b)
	else:
		_rpc_place_belt.rpc_id(Net.HOST_PEER_ID, a, b)


## Asks to pick up belt `index`.
func request_remove_belt(index: int) -> void:
	if Net.is_host():
		_apply_remove_belt(index)
	else:
		_rpc_remove_belt.rpc_id(Net.HOST_PEER_ID, index)


## Asks to stand the Block Compactor at `at` (world), facing `facing`. Moves it if placed.
func request_place_compactor(at: Vector3, facing: float) -> void:
	if Net.is_host():
		_apply_place_compactor(Net.local_peer_id(), at, facing)
	else:
		_rpc_place_compactor.rpc_id(Net.HOST_PEER_ID, at, facing)


func _process(delta: float) -> void:
	if not Net.is_host():
		return
	for i: int in range(_riding.size() - 1, -1, -1):
		_riding[i]["t"] -= delta
		if _riding[i]["t"] <= 0.0:
			var entry: Dictionary = _riding.pop_at(i)
			var amount: float = entry["litres"]
			var value: float = entry["value"]
			_apply_press(amount, value)


## Every PC, when a new pit is built: no belts, no compactor, nothing riding.
func reset_for_new_pit() -> void:
	_riding.clear()
	load_snapshot({})


## Save / late-join data (loads riding the belts are not kept).
func get_snapshot() -> Dictionary:
	return {"belts": belts.duplicate(true), "compactor": compactor_placed, "pos": compactor_pos,
		"yaw": compactor_yaw, "litres": compactor_litres, "value": _compactor_value}


## Restores get_snapshot() data.
func load_snapshot(data: Dictionary) -> void:
	_compactor_value = data.get("value", 0.0)
	var list: Array = data.get("belts", [])
	var placed: bool = data.get("compactor", false)
	var at: Vector3 = data.get("pos", Vector3.ZERO)
	var facing: float = data.get("yaw", 0.0)
	var fill: float = data.get("litres", 0.0)
	_on_line_applied(list, placed, at, facing)
	_on_fill_applied(fill)


## Lines for the debug overlay's "Conveyor line" panel.
func debug_lines() -> PackedStringArray:
	return PackedStringArray([
		"line %s: %d / %d belts, %d in the line, %s, %.1f m" % ["owned" if has_line() else "not bought",
			belts.size(), config.max_belts, (line["belts"] as Array).size(),
			"CONNECTED" if line["connected"] else "not connected", line["length"]],
		"compactor %s: %.0f / %.0f L, %d loads riding" % ["placed" if compactor_placed else "not placed",
			compactor_litres, config.block_litres, _riding.size()],
		"blocks %d sold for $%d (this session, host)" % [blocks_pressed, block_dollars],
	])


@rpc("any_peer", "call_remote", "reliable")
func _rpc_place_belt(a: Vector3, b: Vector3) -> void:
	if Net.is_host():
		_apply_place_belt(multiplayer.get_remote_sender_id(), a, b)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_remove_belt(index: int) -> void:
	if Net.is_host():
		_apply_remove_belt(index)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_place_compactor(at: Vector3, facing: float) -> void:
	if Net.is_host():
		_apply_place_compactor(multiplayer.get_remote_sender_id(), at, facing)


## HOST ONLY.
func _apply_place_belt(peer_id: int, a: Vector3, b: Vector3) -> void:
	if not has_line():
		Net.notify_peer(peer_id, "Buy Conveyor Belts in the shop first.")
		return
	if belts.size() >= config.max_belts:
		Net.notify_peer(peer_id, "All %d belts are laid. Press E on one to pick it up." % config.max_belts)
		return
	a = AutomationLine.snap(a, belts, config.snap_distance)
	b = AutomationLine.snap(b, belts, config.snap_distance)
	var length: float = Vector2(a.x - b.x, a.z - b.z).length()
	if length < config.belt_min_length or length > config.belt_max_length:
		Net.notify_peer(peer_id, "A belt is %.1f to %.0f m long." % [config.belt_min_length, config.belt_max_length])
		return
	for end: Vector3 in [a, b, (a + b) * 0.5]:
		var why: String = _hopper.yard_refusal(end)
		if why != "":
			Net.notify_peer(peer_id, why)
			return
	var list: Array[Dictionary] = belts.duplicate(true)
	list.append({"a": a, "b": b})
	_set_line(list, compactor_placed, compactor_pos, compactor_yaw)


## HOST ONLY.
func _apply_remove_belt(index: int) -> void:
	if index < 0 or index >= belts.size():
		return
	var list: Array[Dictionary] = belts.duplicate(true)
	list.remove_at(index)
	_set_line(list, compactor_placed, compactor_pos, compactor_yaw)


## HOST ONLY.
func _apply_place_compactor(peer_id: int, at: Vector3, facing: float) -> void:
	if not has_line():
		Net.notify_peer(peer_id, "Buy Conveyor Belts in the shop first (the Block Compactor comes with them).")
		return
	var why: String = _hopper.yard_refusal(at)
	if why != "":
		Net.notify_peer(peer_id, why)
		return
	_set_line(belts, true, at, facing)


## HOST ONLY. A load reached the compactor; full blocks are pressed and sold.
func _apply_press(amount: float, value: float) -> void:
	var fill: float = compactor_litres + amount
	_compactor_value += value
	while fill >= config.block_litres:
		var share: float = _compactor_value * config.block_litres / fill
		_compactor_value -= share
		fill -= config.block_litres
		var dollars: int = GameSession.economy.host_sell_ice(share * (_block_multiplier() + extra_multiplier),
				&"ice_block", config.block_litres)
		block_dollars += dollars
		blocks_pressed += 1
		block_pressed.emit(dollars)
		_on_block_remote.rpc(dollars)
	_on_fill_applied(fill)
	_on_fill_applied_remote.rpc(fill)


func _set_line(list: Array[Dictionary], placed: bool, at: Vector3, facing: float) -> void:
	_on_line_applied(list, placed, at, facing)
	_on_line_applied_remote.rpc(list, placed, at, facing)


@rpc("authority", "call_remote", "reliable")
func _on_line_applied_remote(list: Array, placed: bool, at: Vector3, facing: float) -> void:
	_on_line_applied(list, placed, at, facing)


@rpc("authority", "call_remote", "reliable")
func _on_fill_applied_remote(fill: float) -> void:
	_on_fill_applied(fill)


@rpc("authority", "call_remote", "reliable")
func _on_load_remote(amount: float, seconds: float) -> void:
	load_released.emit(amount, seconds)


@rpc("authority", "call_remote", "reliable")
func _on_block_remote(dollars: int) -> void:
	block_pressed.emit(dollars)


## Every PC.
func _on_line_applied(list: Array, placed: bool, at: Vector3, facing: float) -> void:
	belts.assign(list)
	compactor_placed = placed
	compactor_pos = at
	compactor_yaw = facing
	_retrace()


## Every PC.
func _on_fill_applied(fill: float) -> void:
	compactor_litres = fill
	compactor_filled.emit(fill)


func _retrace() -> void:
	var start: Vector3 = _hopper.pos if _hopper != null and _hopper.placed else Vector3.INF
	if start == Vector3.INF:
		line = {"points": PackedVector3Array(), "belts": [], "connected": false, "length": 0.0}
	else:
		line = AutomationLine.trace(start, belts, compactor_pos, compactor_placed, config.snap_distance * 0.5)
	line_changed.emit()


# The compactor's price multiplier with Production upgrades (StatIds.BLOCK_PRICE).
func _block_multiplier() -> float:
	if GameSession.upgrades == null:
		return config.block_value_multiplier
	return GameSession.upgrades.get_stat(StatIds.BLOCK_PRICE, config.block_value_multiplier)
