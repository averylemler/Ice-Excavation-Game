class_name CollectionService
extends Node
## Every kind of find the team has ever freed, across pits: how many times
## and in the best condition. Shown on the find board at camp (FindBoard),
## and the base for cold cases (ColdCaseService).
## Freeing a find (SpecimenService.specimen_freed, on the host) ->
## _apply_collect() on the host -> _on_collected() on every PC -> collected.
## Must NOT move finds or change money.

## Emitted on every PC when a find is added. first_time = never found before.
## loaded = restored from a save or a join (no celebration).
signal collected(definition: SpecimenDefinition, first_time: bool, loaded: bool)
## Emitted on every PC when the records are replaced (a save, a join, a clear).
signal reset()

@export var config: CollectionConfig

## id -> {"times": int, "best_condition": float}.
var records: Dictionary[StringName, Dictionary] = {}

var _all: Array[SpecimenDefinition] = []
var _by_id: Dictionary[StringName, SpecimenDefinition] = {}


func _ready() -> void:
	assert(config != null, "CollectionService needs a CollectionConfig")
	for res: Resource in ResourceCatalog.load_all(config.definitions_folder):
		var def: SpecimenDefinition = res as SpecimenDefinition
		if def != null:
			_all.append(def)
			_by_id[def.id] = def
	# Board order: cheapest (shallow, common) first.
	_all.sort_custom(func(a: SpecimenDefinition, b: SpecimenDefinition) -> bool:
		return a.base_bonus < b.base_bonus if a.base_bonus != b.base_bonus else String(a.id) < String(b.id))


## Listens for freed finds. Called by the level.
func setup(specimens: SpecimenService) -> void:
	specimens.specimen_freed.connect(func(def: SpecimenDefinition, condition: float, _bonus: int) -> void:
		if Net.is_host():
			_apply_collect(def.id, condition))


## Every kind of find in the game, in board order.
func all_definitions() -> Array[SpecimenDefinition]:
	return _all


## True if this kind of find was ever freed.
func has_found(id: StringName) -> bool:
	return records.has(id)


## How many kinds of find were freed at least once.
func found_count() -> int:
	return records.size()


## Save / late-join data.
func get_snapshot() -> Dictionary:
	var out: Dictionary = {}
	for id: StringName in records:
		out[String(id)] = records[id].duplicate()
	return {"records": out}


## Restores get_snapshot() data.
func load_snapshot(data: Dictionary) -> void:
	records.clear()
	reset.emit()
	var saved: Dictionary = data.get("records", {})
	for key: Variant in saved:
		var id: StringName = StringName(str(key))
		var entry: Dictionary = saved[key]
		var times: int = entry.get("times", 1)
		var best: float = entry.get("best_condition", 0.0)
		records[id] = {"times": times, "best_condition": best}
		if _by_id.has(id):
			collected.emit(_by_id[id], true, true)


## Lines for the debug overlay's collection panel.
func debug_lines() -> PackedStringArray:
	var lines: PackedStringArray = PackedStringArray(["found %d of %d kinds" % [records.size(), _all.size()]])
	for id: StringName in records:
		lines.append("  %s x%d best %.0f %%" % [id, records[id]["times"], records[id]["best_condition"]])
	return lines


## HOST ONLY: records a find as if it was freed (cheats, tests).
func host_collect(id: StringName, condition: float = 100.0) -> void:
	assert(Net.is_host())
	_apply_collect(id, condition)


## HOST ONLY: forgets the whole collection (cheat).
func host_clear() -> void:
	assert(Net.is_host())
	load_snapshot({})
	_rpc_load.rpc(get_snapshot())


## HOST ONLY. The only place a record is added.
func _apply_collect(id: StringName, condition: float) -> void:
	if not _by_id.has(id):
		return
	_on_collected(id, condition)
	_on_collected_remote.rpc(id, condition)


## Host -> other peers.
@rpc("authority", "call_remote", "reliable")
func _on_collected_remote(id: StringName, condition: float) -> void:
	_on_collected(id, condition)


## Host -> other peers: replace everything (after a clear).
@rpc("authority", "call_remote", "reliable")
func _rpc_load(data: Dictionary) -> void:
	load_snapshot(data)


## Every PC: store and announce.
func _on_collected(id: StringName, condition: float) -> void:
	var first: bool = not records.has(id)
	var entry: Dictionary = records.get(id, {"times": 0, "best_condition": 0.0})
	var times: int = entry["times"]
	var best: float = entry["best_condition"]
	entry["times"] = times + 1
	entry["best_condition"] = maxf(best, condition)
	records[id] = entry
	collected.emit(_by_id[id], first, false)
