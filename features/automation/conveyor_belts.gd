class_name ConveyorBelts
extends Node
## The layout half of ConveyorService (split to keep scripts short): the
## built belts, Block Compactors and Trading Chutes beside the pit (Avery:
## as many conveyor systems as you like), and the lines they make
## (AutomationLine.trace_network). Each Hopper sends loose ice down its line
## to a compactor, a chute or the bear shop; each compactor sends its blocks
## down its own line to a chute or the shop. Machines are built from paid
## blueprints (BlueprintService calls host_build_*); belts can be taken down.
## request_* -> _apply_* (host) -> _on_layout_applied (every PC). World space.
## ConveyorService adds the ice riding the lines, pressing and selling.

## Every PC: belts or machines changed (the lines were traced again).
signal line_changed()

@export var config: AutomationConfig

## Built belts: {"a": Vector3, "b": Vector3} (world). Every PC.
var belts: Array[Dictionary] = []
## Built Block Compactors: {"id": int, "pos": Vector3, "yaw": float,
## "litres": float (toward the next block), "stock": float (blocks waiting)}.
var compactors: Array[Dictionary] = []
## Built Trading Chutes: {"id": int, "pos": Vector3, "yaw": float}.
var chutes: Array[Dictionary] = []
## Every line the belts make (AutomationLine.trace_network), connected or
## not, with "source" "h:<id>" (a hopper) or "c:<id>" (a compactor's blocks)
## and "sink" "c:<id>", "t:<id>" (a chute) or "shop". Every PC.
var lines: Array[Dictionary] = []
## Where the bear shop takes ice off a belt (world; INF: none).
var store_pos: Vector3 = Vector3.INF
## The first compactor, for older callers (bear operators stand by it).
var compactor_placed: bool = false
var compactor_pos: Vector3 = Vector3.ZERO
var compactor_yaw: float = 0.0

var _hopper: HopperService = null
var _deck: Callable = Callable()
var _store: Node3D = null
var _next_id: int = 1


## The hoppers lines start at (their positions and their yard rule), where
## the bear shop takes ice off a belt, and `on_deck` (world point -> bool:
## the camp deck or boardwalk, where belts may also go). Called by the level.
func setup(hopper: HopperService, store: Node3D = null, on_deck: Callable = Callable()) -> void:
	_hopper = hopper
	_store = store
	_deck = on_deck
	hopper.layout_changed.connect(retrace)


## True if the team bought the conveyor belts and Block Compactor.
func has_line() -> bool:
	return GameSession.upgrades != null and GameSession.upgrades.is_owned(config.line_upgrade)


## True if the team bought the Trading Chute.
func has_chute() -> bool:
	return GameSession.upgrades != null and GameSession.upgrades.is_owned(config.chute_upgrade)


## The line that starts at machine `source` ("h:<id>" or "c:<id>"), or an
## empty line.
func line_from(source: String) -> Dictionary:
	for line: Dictionary in lines:
		if line["source"] == source:
			return line
	return AutomationLine.NONE


## True if a line of belts runs from hopper `hopper_id` to a machine that takes ice.
func hopper_connected(hopper_id: int) -> bool:
	return line_from("h:%d" % hopper_id)["connected"]


## True if blocks ride a belt from compactor `id` to a chute or the shop.
func blocks_ride(id: int) -> bool:
	return line_from("c:%d" % id)["connected"]


## Index in `compactors` of compactor `id`, or -1.
func compactor_index(id: int) -> int:
	for i: int in compactors.size():
		if compactors[i]["id"] == id:
			return i
	return -1


## Where machine `key` ("h:<id>", "c:<id>", "t:<id>", "shop") stands
## (world), or INF if it is gone.
func machine_pos(key: String) -> Vector3:
	if key == "shop":
		return store_pos
	var id: int = int(key.substr(2))
	var list: Array[Dictionary] = compactors if key.begins_with("c:") else chutes
	if key.begins_with("h:"):
		var at: int = _hopper.index_of(id)
		return _hopper.hoppers[at]["pos"] if at >= 0 else Vector3.INF
	for m: Dictionary in list:
		if m["id"] == id:
			return m["pos"]
	return Vector3.INF


## Why a belt may not run through `at` (world), or "" if it may: on the
## snow beside the pit, or over the camp deck and boardwalk. Every PC.
func belt_refusal(at: Vector3) -> String:
	var why: String = _hopper.yard_refusal(at)
	if why != "" and _deck.is_valid() and _deck.call(at):
		return ""
	return why


## Asks to take down built belt `index` (X on it; no refund).
func request_remove_belt(index: int) -> void:
	if Net.is_host():
		_apply_remove_belt(index)
	else:
		_rpc_remove_belt.rpc_id(Net.HOST_PEER_ID, index)


## HOST ONLY: a finished belt blueprint becomes a belt from a to b.
func host_build_belt(a: Vector3, b: Vector3) -> void:
	assert(Net.is_host())
	var list: Array[Dictionary] = belts.duplicate(true)
	list.append({"a": a, "b": b})
	_set_layout(list, compactors, chutes)


## HOST ONLY: a finished blueprint becomes a Block Compactor.
func host_build_compactor(at: Vector3, facing: float) -> void:
	assert(Net.is_host())
	var list: Array[Dictionary] = compactors.duplicate(true)
	list.append({"id": _take_id(), "pos": at, "yaw": facing, "litres": 0.0, "stock": 0.0})
	_set_layout(belts, list, chutes)


## HOST ONLY: a finished blueprint becomes a Trading Chute.
func host_build_chute(at: Vector3, facing: float) -> void:
	assert(Net.is_host())
	var list: Array[Dictionary] = chutes.duplicate(true)
	list.append({"id": _take_id(), "pos": at, "yaw": facing})
	_set_layout(belts, compactors, list)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_remove_belt(index: int) -> void:
	if Net.is_host():
		_apply_remove_belt(index)


## HOST ONLY.
func _apply_remove_belt(index: int) -> void:
	if index < 0 or index >= belts.size():
		return
	var list: Array[Dictionary] = belts.duplicate(true)
	list.remove_at(index)
	_set_layout(list, compactors, chutes)


func _take_id() -> int:
	_next_id += 1
	return _next_id - 1


## HOST ONLY: sends the whole layout to every PC.
func _set_layout(belt_list: Array[Dictionary], compactor_list: Array[Dictionary], chute_list: Array[Dictionary]) -> void:
	_on_layout_applied(belt_list, compactor_list, chute_list, _next_id)
	_on_layout_applied_remote.rpc(belt_list, compactor_list, chute_list, _next_id)


@rpc("authority", "call_remote", "reliable")
func _on_layout_applied_remote(belt_list: Array, compactor_list: Array, chute_list: Array, next_id: int) -> void:
	_on_layout_applied(belt_list, compactor_list, chute_list, next_id)


## Every PC.
func _on_layout_applied(belt_list: Array, compactor_list: Array, chute_list: Array, next_id: int) -> void:
	belts.assign(belt_list)
	compactors.assign(compactor_list)
	chutes.assign(chute_list)
	_next_id = maxi(next_id, 1)
	retrace()


## Traces every line again: hoppers first (to a compactor, a chute or the
## shop), then each compactor's blocks (to a chute or the shop). Every PC;
## the level calls it when the bear shop moves.
func retrace() -> void:
	store_pos = _store.global_position if _store != null and _store.is_inside_tree() else Vector3.INF
	compactor_placed = not compactors.is_empty()
	compactor_pos = compactors[0]["pos"] if compactor_placed else Vector3.ZERO
	compactor_yaw = compactors[0]["yaw"] if compactor_placed else 0.0
	var takers: Array[Dictionary] = []
	for chute: Dictionary in chutes:
		takers.append({"key": "t:%d" % chute["id"], "pos": chute["pos"], "reach": AutomationLine.CHUTE_REACH})
	if store_pos != Vector3.INF:
		takers.append({"key": "shop", "pos": store_pos, "reach": AutomationLine.STORE_REACH})
	var presses: Array[Dictionary] = []
	for c: Dictionary in compactors:
		presses.append({"key": "c:%d" % c["id"], "pos": c["pos"], "reach": AutomationLine.COMPACTOR_REACH})
	var sources: Array[Dictionary] = []
	if _hopper != null:
		for h: Dictionary in _hopper.hoppers:
			sources.append({"key": "h:%d" % h["id"], "pos": h["pos"], "reach": AutomationLine.HOPPER_REACH,
				"sinks": presses + takers})
	for c: Dictionary in compactors:
		sources.append({"key": "c:%d" % c["id"], "pos": c["pos"], "reach": AutomationLine.COMPACTOR_REACH,
			"sinks": takers})
	lines = AutomationLine.trace_network(sources, belts, config.snap_distance * 0.5)
	line_changed.emit()
