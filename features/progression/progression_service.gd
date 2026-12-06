class_name ProgressionService
extends Node
## Which level (find) is being dug, which are unlocked, and the compendium
## records of everything freed so far. Levels unlock in a fixed order; any
## finished level can be replayed. Host-owned like every other service.
## Must NOT build ice or specimens itself: it announces level_started and the
## level scene (levels/dig_site.gd) rebuilds.

## Emitted on every peer when a level should be (re)built.
signal level_started(index: int, definition: SpecimenDefinition)
## Emitted on every peer when the compendium records change.
signal records_changed()

@export var level_list: LevelList

var current_index: int = 0
## id -> {"best_condition": float, "times_freed": int, "first_freed": String}
var _records: Dictionary = {}


func _ready() -> void:
	assert(level_list != null and not level_list.levels.is_empty(), "ProgressionService needs a LevelList")


## Starts listening for "freed". Called by the level once services exist.
func setup(specimen_service: SpecimenService) -> void:
	specimen_service.specimen_freed.connect(_on_specimen_freed)


## Number of levels in the game.
func get_level_count() -> int:
	return level_list.levels.size()


## The definition of level i.
func get_definition(index: int) -> SpecimenDefinition:
	return level_list.levels[index]


## The level being dug right now.
func current_definition() -> SpecimenDefinition:
	return level_list.levels[current_index]


## True if the find of level i has been freed at least once.
func is_completed(index: int) -> bool:
	return _records.has(String(level_list.levels[index].id))


## True if level i may be started: the first level, or any level up to one
## past the furthest find freed so far. (So finds added before ones you've
## already freed are open too.)
func is_unlocked(index: int) -> bool:
	if index == 0:
		return true
	for j: int in range(index - 1, get_level_count()):
		if is_completed(j):
			return true
	return false


## Level index of a find id, or -1.
func index_of(id: StringName) -> int:
	for i: int in get_level_count():
		if level_list.levels[i].id == id:
			return i
	return -1


## Index of the next level after the current one, or -1 if it is locked or the last.
func next_index() -> int:
	var n: int = current_index + 1
	return n if n < get_level_count() and is_unlocked(n) else -1


## Compendium record for a find ({} if never freed).
func get_record(id: StringName) -> Dictionary:
	return _records.get(String(id), {})


## Asks to start (or replay) a level. Anyone may call (the Dig menu does).
func request_start_level(index: int) -> void:
	if Net.is_host():
		_apply_start_level(Net.local_peer_id(), index)
	else:
		_rpc_request_start_level.rpc_id(Net.HOST_PEER_ID, index)


## Save / late-join data.
func get_snapshot() -> Dictionary:
	return {"current_id": String(current_definition().id), "records": _records.duplicate(true)}


## Restores get_snapshot() data. Rebuilds the level if it differs.
func load_snapshot(data: Dictionary) -> void:
	var records: Dictionary = data.get("records", {})
	_on_records_applied(records)
	var current_id: String = data.get("current_id", "")
	var index: int = maxi(0, index_of(StringName(current_id)))
	if index != current_index and index >= 0 and index < get_level_count():
		_on_level_applied(index)


## HOST ONLY: unlocks every level (cheat `unlock_all_levels`).
func host_unlock_all() -> void:
	var records: Dictionary = _records.duplicate(true)
	for def: SpecimenDefinition in level_list.levels:
		if not records.has(String(def.id)):
			records[String(def.id)] = {"best_condition": 0.0, "times_freed": 0, "first_freed": "cheat"}
	_set_records(records)


## Lines for the debug overlay's progression panel.
func debug_lines() -> PackedStringArray:
	return PackedStringArray([
		"level %d/%d: %s  next: %d" % [current_index + 1, get_level_count(), current_definition().id, next_index()],
		"found: %s" % str(_records.keys()),
	])


## Client -> host.
@rpc("any_peer", "call_remote", "reliable")
func _rpc_request_start_level(index: int) -> void:
	if Net.is_host():
		_apply_start_level(multiplayer.get_remote_sender_id(), index)


## HOST ONLY. The only place the current level changes during play.
func _apply_start_level(peer_id: int, index: int) -> void:
	if index < 0 or index >= get_level_count() or not is_unlocked(index):
		Net.notify_peer(peer_id, "That dig is still locked.")
		return
	_on_level_applied(index)
	_on_level_applied_remote.rpc(index)
	Log.info(&"progression", "Level %d started (%s)" % [index, current_definition().id])


## Host -> other peers.
@rpc("authority", "call_remote", "reliable")
func _on_level_applied_remote(index: int) -> void:
	_on_level_applied(index)


## Every peer: switch level and tell the level scene to rebuild.
func _on_level_applied(index: int) -> void:
	current_index = index
	level_started.emit(index, current_definition())


func _on_specimen_freed(definition: SpecimenDefinition, condition: float, _bonus: int) -> void:
	if not Net.is_host():
		return
	var records: Dictionary = _records.duplicate(true)
	var key: String = String(definition.id)
	var rec: Dictionary = records.get(key, {"best_condition": 0.0, "times_freed": 0,
			"first_freed": Time.get_date_string_from_system()})
	var best: float = rec["best_condition"]
	var times: int = rec["times_freed"]
	rec["best_condition"] = maxf(best, condition)
	rec["times_freed"] = times + 1
	records[key] = rec
	_set_records(records)


func _set_records(records: Dictionary) -> void:
	_on_records_applied(records)
	_on_records_applied_remote.rpc(records)


## Host -> other peers.
@rpc("authority", "call_remote", "reliable")
func _on_records_applied_remote(records: Dictionary) -> void:
	_on_records_applied(records)


## Every peer: store the compendium records.
func _on_records_applied(records: Dictionary) -> void:
	_records = records
	records_changed.emit()
