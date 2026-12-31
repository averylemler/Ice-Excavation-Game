class_name HearthstarService
extends Node
## Host authority for which pieces of the Hearthstar the team has found
## (Avery: one in each lost city, next to the note and the bear; each goes
## into the museum). Pieces stay found across pits and expeditions.
## request_take_piece() -> _apply_take() on the host -> _on_found_applied()
## on every PC -> piece_taken, and completed once all are there.
## Saved as section "hearthstar", sent to joining players.
## Must NOT know where pieces lie or draw anything (HearthstarStand does).

## Every PC: the found pieces changed. `index` = the new one, or -1 after a
## load, a join or a cheat.
signal piece_taken(index: int)
## Every PC: the last piece was just found (not sent again when a save loads).
signal completed()

@export var config: HearthstarConfig

## Which pieces are found, in expedition order. Every PC.
var found: Array[bool] = []


func _ready() -> void:
	assert(config != null and config.count() > 0, "HearthstarService needs a HearthstarConfig")
	found = _as_list([])


## Takes piece `index` (0 = the first expedition's). Anyone may call; the
## host refuses a piece the team already has.
func request_take_piece(index: int) -> void:
	if Net.is_host():
		_apply_take(index)
	else:
		_rpc_request_take.rpc_id(Net.HOST_PEER_ID, index)


## True if the team has piece `index`.
func has_piece(index: int) -> bool:
	return index >= 0 and index < found.size() and found[index]


## How many pieces are found.
func found_count() -> int:
	return found.count(true)


## True once every piece is found.
func is_whole() -> bool:
	return found_count() == config.count()


## HOST ONLY, cheat `hearthstar_reset` and tests: no pieces found.
func host_reset() -> void:
	assert(Net.is_host())
	_on_found_applied([], -1)
	_on_found_applied_remote.rpc([], -1)


## Save / late-join data.
func get_snapshot() -> Dictionary:
	var ids: Array[int] = []
	for i: int in found.size():
		if found[i]:
			ids.append(i)
	return {"found": ids}


## Restores get_snapshot() data. Older saves have no section: no pieces.
func load_snapshot(data: Dictionary) -> void:
	var ids: Array = data.get("found", [])
	_on_found_applied(ids, -1)


## Lines for the debug overlay's "Hearthstar" panel.
func debug_lines() -> PackedStringArray:
	var lines: PackedStringArray = PackedStringArray(["%d / %d pieces%s" % [found_count(), config.count(), ", whole" if is_whole() else ""]])
	for i: int in config.count():
		lines.append("%s %d %s" % ["[x]" if found[i] else "[ ]", i + 1, config.names[i]])
	return lines


## Client -> host.
@rpc("any_peer", "call_remote", "reliable")
func _rpc_request_take(index: int) -> void:
	if Net.is_host():
		_apply_take(index)


## HOST ONLY. The only place a piece becomes found.
func _apply_take(index: int) -> void:
	if index < 0 or index >= config.count() or found[index]:
		return
	var ids: Array = (get_snapshot()["found"] as Array).duplicate()
	ids.append(index)
	_on_found_applied(ids, index)
	_on_found_applied_remote.rpc(ids, index)


## Host -> other peers.
@rpc("authority", "call_remote", "reliable")
func _on_found_applied_remote(ids: Array, index: int) -> void:
	_on_found_applied(ids, index)


## Every PC: store and announce.
func _on_found_applied(ids: Array, index: int) -> void:
	found = _as_list(ids)
	piece_taken.emit(index)
	if index >= 0:
		Log.info(&"hearthstar", "Piece %d found (%d / %d)" % [index + 1, found_count(), config.count()])
		if is_whole():
			completed.emit()


# Indices from a save or the network (numbers may arrive as floats) as flags.
func _as_list(ids: Array) -> Array[bool]:
	var out: Array[bool] = []
	out.resize(config.count())
	out.fill(false)
	for entry: Variant in ids:
		var i: int = str(entry).to_int()
		if i >= 0 and i < out.size():
			out[i] = true
	return out
