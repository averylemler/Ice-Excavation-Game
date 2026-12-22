class_name LineMachineList
extends Node
## The list half of LineMachineService (split to keep scripts short, like
## HopperList): the machines that stand along a conveyor line (Avery), each
## built from a paid blueprint: the Belt Splitter (one belt in, two out), the
## Sorter (each kind of ice down its own belt), the Storage Silo (holds ice
## when the line backs up) and the Ice Polisher (blocks into clear ice).
## Building one, a Sorter's routes, and sending the list to every PC.
## Must NOT move ice or change money.

## Every PC: a machine was built, or all were replaced (the lines trace again).
signal layout_changed()
## Every PC: a machine's ice, state or routes changed.
signal machine_changed(id: int)

const SPLITTER: String = "s"
const SORTER: String = "r"
const SILO: String = "b"
const POLISHER: String = "p"
const TITLES: Dictionary[String, String] = {SPLITTER: "Belt Splitter", SORTER: "Sorter", SILO: "Storage Silo", POLISHER: "Ice Polisher"}
## Belts that can leave each kind of machine.
const _OUTS: Dictionary[String, int] = {SPLITTER: 2, SORTER: 3, SILO: 1, POLISHER: 1}

@export var config: AutomationConfig

## Each: {"id": int, "key": String ("<kind>:<id>"), "kind": String, "pos":
## Vector3, "yaw": float, "litres": float (all the ice in it), "ready": float
## (polishers: polished, waiting), "clear": float (of that, clear ice), "stuck":
## bool (has ice none of its belts will take), "routes": PackedInt32Array
## (sorters: pit layer -> belt out, 0 is the first one laid)}. Every PC.
var machines: Array[Dictionary] = []

var _next_id: int = 1


## True if `key` names one of these machines ("s:3"; "h:1" and "shop" don't).
static func is_key(key: String) -> bool:
	return key.length() > 2 and key[1] == ":" and TITLES.has(key[0])


## How many belts can leave a machine of `kind`.
static func outs(kind: String) -> int:
	return _OUTS[kind]


## The shop upgrade that unlocks `kind`.
func upgrade_of(kind: String) -> StringName:
	return {SPLITTER: config.splitter_upgrade, SORTER: config.sorter_upgrade, SILO: config.silo_upgrade,
		POLISHER: config.polisher_upgrade}[kind]


## True if the team bought `kind` (SPLITTER, SORTER, SILO or POLISHER).
func has_kind(kind: String) -> bool:
	return GameSession.owns(upgrade_of(kind))


## How many of `kind` are built.
func count_of(kind: String) -> int:
	return machines.filter(func(m: Dictionary) -> bool: return m["kind"] == kind).size()


## Machine `id`, or {} if it is gone.
func machine(id: int) -> Dictionary:
	for m: Dictionary in machines:
		if m["id"] == id:
			return m
	return {}


## Machine `key` ("s:3", or a line's source "s:3/1"), or {}.
func by_key(key: String) -> Dictionary:
	return machine(int(key.get_slice("/", 0).substr(2)))


## Where machine `key` stands (world), or INF if it is gone.
func pos_of(key: String) -> Vector3:
	var m: Dictionary = by_key(key)
	return m["pos"] if not m.is_empty() else Vector3.INF


## Where a bear stands to use machine `id` (world): at its side.
func side_world(id: int) -> Vector3:
	var m: Dictionary = machine(id)
	return (m["pos"] as Vector3) + Basis(Vector3.UP, m["yaw"] as float) * Vector3(1.4, 0.0, 0.0)


## Asks for sorter `id` to send pit layer `layer` down its belt number `out`.
func request_route(id: int, layer: int, out: int) -> void:
	if Net.is_host():
		_apply_route(id, layer, out)
	else:
		_rpc_route.rpc_id(Net.HOST_PEER_ID, id, layer, out)


## HOST ONLY: a finished blueprint becomes a machine of `kind`.
func host_build(kind: String, at: Vector3, facing: float) -> void:
	assert(Net.is_host())
	var list: Array[Dictionary] = machines.duplicate(true)
	list.append({"id": _next_id, "key": "%s:%d" % [kind, _next_id], "kind": kind, "pos": at, "yaw": facing,
		"litres": 0.0, "ready": 0.0, "clear": 0.0, "stuck": false, "routes": _default_routes() if kind == SORTER else PackedInt32Array()})
	_next_id += 1
	_set_machines(list)


# A new sorter sends ice deep enough to turn clear down its second belt.
func _default_routes() -> PackedInt32Array:
	var routes: PackedInt32Array = PackedInt32Array()
	for layer: int in IceLoad.layer_count():
		routes.append(1 if layer >= config.clear_min_layer else 0)
	return routes


@rpc("any_peer", "call_remote", "reliable")
func _rpc_route(id: int, layer: int, out: int) -> void:
	if Net.is_host():
		_apply_route(id, layer, out)


## HOST ONLY. The only place a sorter's routes change.
func _apply_route(id: int, layer: int, out: int) -> void:
	var m: Dictionary = machine(id)
	if m.is_empty() or m["kind"] != SORTER or out < 0 or out >= outs(SORTER):
		return
	var routes: PackedInt32Array = (m["routes"] as PackedInt32Array).duplicate()
	if layer < 0 or layer >= routes.size():
		return
	routes[layer] = out
	_set_one(id, {"routes": routes})


func _set_machines(list: Array[Dictionary]) -> void:
	_on_machines_applied(list, _next_id)
	_on_machines_applied_remote.rpc(list, _next_id)


@rpc("authority", "call_remote", "reliable")
func _on_machines_applied_remote(list: Array, next_id: int) -> void:
	_on_machines_applied(list, next_id)


## Every PC.
func _on_machines_applied(list: Array, next_id: int) -> void:
	machines.assign(list)
	_next_id = maxi(next_id, 1)
	layout_changed.emit()


func _set_one(id: int, changes: Dictionary) -> void:
	_on_one_applied(id, changes)
	_on_one_applied_remote.rpc(id, changes)


@rpc("authority", "call_remote", "reliable")
func _on_one_applied_remote(id: int, changes: Dictionary) -> void:
	_on_one_applied(id, changes)


## Every PC: `changes` are the keys of machine `id` that are new.
func _on_one_applied(id: int, changes: Dictionary) -> void:
	var m: Dictionary = machine(id)
	if m.is_empty():
		return
	m.merge(changes, true)
	machine_changed.emit(id)
