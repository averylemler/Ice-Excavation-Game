class_name HopperNames
extends Node
## What each hopper is called (Avery): "Hopper 1", "Hopper 2", ... in the
## order they were built, until a player renames it. Child "Names" of
## HopperService, which saves it with its own section and sends it to joining
## players. Only the names players typed are stored.
## request_rename -> _apply_rename (host) -> _on_renamed_applied (every PC).
## Must NOT change anything but names.

## Every PC: a hopper was renamed, or a save's names were loaded.
signal names_changed()

## The shop's place in "hopper id" lists: hopper ids start at 1.
const NO_HOPPER: int = 0

var _hoppers: HopperList = null
var _custom: Dictionary[int, String] = {}  # hopper id -> name a player gave it


## The hoppers it names. Called by HopperService.
func setup(hoppers: HopperList) -> void:
	_hoppers = hoppers


## Hopper `id`'s name.
func name_of(id: int) -> String:
	return _custom.get(id, "Hopper %d" % id)


## Asks to call hopper `id` `new_name`. An empty name gives it its number back.
func request_rename(id: int, new_name: String) -> void:
	if Net.is_host():
		_apply_rename(id, new_name)
	else:
		_rpc_rename.rpc_id(Net.HOST_PEER_ID, id, new_name)


## `text` as a name: one line, no spaces around it, at most hopper_name_max letters.
func clean(text: String) -> String:
	return text.replace("\n", " ").replace("\t", " ").strip_escapes().strip_edges() \
			.left(_hoppers.config.hopper_name_max).strip_edges()


## Save / late-join data: hopper id -> name, renamed hoppers only.
func get_snapshot() -> Dictionary:
	return _custom.duplicate()


## Restores get_snapshot() data ({} for older saves and new pits).
func load_snapshot(data: Dictionary) -> void:
	_custom.assign(data)
	names_changed.emit()


@rpc("any_peer", "call_remote", "reliable")
func _rpc_rename(id: int, new_name: String) -> void:
	if Net.is_host():
		_apply_rename(id, new_name)


## HOST ONLY. The only place a name changes.
func _apply_rename(id: int, new_name: String) -> void:
	if _hoppers.index_of(id) < 0:
		return
	var cleaned: String = clean(new_name)
	_on_renamed_applied(id, cleaned)
	_on_renamed_applied_remote.rpc(id, cleaned)


@rpc("authority", "call_remote", "reliable")
func _on_renamed_applied_remote(id: int, new_name: String) -> void:
	_on_renamed_applied(id, new_name)


## Every PC.
func _on_renamed_applied(id: int, new_name: String) -> void:
	if new_name == "":
		_custom.erase(id)
	else:
		_custom[id] = new_name
	names_changed.emit()
