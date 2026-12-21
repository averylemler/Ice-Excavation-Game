class_name HopperList
extends Node
## The list half of HopperService (split to keep scripts short, like
## WorkerCrew and ConveyorBelts): the built hoppers, building one, their
## names (child HopperNames), where they may stand, and sending the list to
## every PC. HopperService adds the ice.
## Must NOT move ice or change money.

## Every PC: a hopper was built, renamed, changed mode or its fill changed.
signal hopper_changed()
## Every PC: a hopper was built or removed (the conveyor lines trace again).
signal layout_changed()

## LINE when a connected conveyor line takes its ice (set by the host), else HOLD.
enum Mode { HOLD, LINE }

@export var config: AutomationConfig

## Built hoppers: {"id": int, "pos": Vector3, "yaw": float, "litres": float, "mode": int}. Every PC.
var hoppers: Array[Dictionary] = []
## True once any hopper stands.
var placed: bool = false
## The first hopper's mode and ice (tests, cheats).
var mode: int = Mode.HOLD
var litres: float = 0.0
## What each hopper is called (child node "Names").
var names: HopperNames = HopperNames.new()

var _terrain: PitTerrain = null
var _pit: PitConfig = null
var _next_id: int = 1


func _ready() -> void:
	names.name = "Names"
	names.setup(self)
	add_child(names)
	names.names_changed.connect(hopper_changed.emit)


## True if the team bought the hopper.
func has_hopper() -> bool:
	return GameSession.owns(config.hopper_upgrade)


## Index in `hoppers` of hopper `id`, or -1.
func index_of(id: int) -> int:
	for i: int in hoppers.size():
		if hoppers[i]["id"] == id:
			return i
	return -1


## Where a bear stands to use hopper number `index` (world): in front of its chute.
func front_world(index: int) -> Vector3:
	var facing: float = hoppers[index]["yaw"]
	return (hoppers[index]["pos"] as Vector3) + Basis(Vector3.UP, facing) * Vector3(0.0, 0.0, 1.4)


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


## HOST ONLY: a finished blueprint becomes a hopper at `at`, facing `facing`.
func host_build(at: Vector3, facing: float) -> void:
	assert(Net.is_host())
	var list: Array[Dictionary] = hoppers.duplicate(true)
	list.append({"id": _next_id, "pos": at, "yaw": facing, "litres": 0.0, "mode": Mode.HOLD})
	_next_id += 1
	_set_hoppers(list)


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
	var first: Dictionary = hoppers[0] if placed else {"mode": Mode.HOLD, "litres": 0.0}
	mode = first["mode"]
	litres = first["litres"]
	hopper_changed.emit()
