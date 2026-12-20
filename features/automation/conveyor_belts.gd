class_name ConveyorBelts
extends Node
## The belts half of ConveyorService (split to keep scripts short): belts the
## team lays on the snow outside the rim, the camp deck or the boardwalk, where
## the Block Compactor stands, and the lines they make (AutomationLine.trace_all:
## hopper -> compactor or bear shop, compactor -> bear shop).
## request_* -> _apply_* (host) -> _on_line_applied (every PC). World space.
## ConveyorService adds the ice riding them and the compactor's blocks.

## Every PC: belts or the compactor changed (the line was traced again).
signal line_changed()

@export var config: AutomationConfig

## Belts: {"a": Vector3, "b": Vector3} (world); ice rides from a to b.
var belts: Array[Dictionary] = []
var compactor_placed: bool = false
var compactor_pos: Vector3 = Vector3.ZERO
var compactor_yaw: float = 0.0
## The line from the hopper (AutomationLine.trace_all: to the compactor, or
## "to_store"). Every PC.
var line: Dictionary = {"points": PackedVector3Array(), "belts": [], "connected": false, "length": 0.0, "to_store": false}
## The line from the compactor to the shop (blocks ride it). Every PC.
var block_line: Dictionary = {"points": PackedVector3Array(), "belts": [], "connected": false, "length": 0.0, "to_store": true}
## Where the bear shop takes ice off a belt (world; INF: none).
var store_pos: Vector3 = Vector3.INF

var _hopper: HopperService = null
var _deck: Callable = Callable()
var _store: Node3D = null


## The hopper the line starts at (its position and its yard rule), where the
## bear shop takes ice off a belt, and `on_deck` (world point -> bool: the
## camp deck or boardwalk, where belts may also go). Called by the level.
func setup(hopper: HopperService, store: Node3D = null, on_deck: Callable = Callable()) -> void:
	_hopper = hopper
	_store = store
	_deck = on_deck
	hopper.hopper_changed.connect(_retrace)


## True if the team bought the conveyor belts and Block Compactor.
func has_line() -> bool:
	return GameSession.upgrades != null and GameSession.upgrades.is_owned(config.line_upgrade)


## True if a line of belts runs from `hopper` to a placed compactor or the bear shop.
func is_connected_to(hopper: HopperService) -> bool:
	var connected: bool = line["connected"]
	var to_store: bool = line["to_store"]
	return hopper == _hopper and connected and (compactor_placed or to_store)


## True if blocks ride a belt from the compactor to the shop.
func blocks_ride_to_store() -> bool:
	var connected: bool = block_line["connected"]
	return compactor_placed and connected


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
		if why != "" and _deck.is_valid() and _deck.call(end):
			why = ""  # belts may also run over the camp deck and boardwalk to the shop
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


func _set_line(list: Array[Dictionary], placed: bool, at: Vector3, facing: float) -> void:
	_on_line_applied(list, placed, at, facing)
	_on_line_applied_remote.rpc(list, placed, at, facing)


@rpc("authority", "call_remote", "reliable")
func _on_line_applied_remote(list: Array, placed: bool, at: Vector3, facing: float) -> void:
	_on_line_applied(list, placed, at, facing)


## Every PC.
func _on_line_applied(list: Array, placed: bool, at: Vector3, facing: float) -> void:
	belts.assign(list)
	compactor_placed = placed
	compactor_pos = at
	compactor_yaw = facing
	_retrace()


func _retrace() -> void:
	store_pos = _store.global_position if _store != null and _store.is_inside_tree() else Vector3.INF
	var start: Vector3 = _hopper.pos if _hopper != null and _hopper.placed else Vector3.INF
	var lines: Dictionary = AutomationLine.trace_all(start, belts, compactor_pos, compactor_placed, store_pos,
			config.snap_distance * 0.5)
	line = lines["line"]
	block_line = lines["blocks"]
	line_changed.emit()
