class_name RappelService
extends Node
## Host authority for rappel ropes: hooks the team set on a ledge or the pit
## rim, each with a rope hanging straight down to the floor below. Ropes are
## climbed like ladders but much faster (RappelConfig.climb_speed).
## Follows request_* -> _apply_* (host) -> _on_*_applied (every PC).
## Must NOT move players or change money; RappelPlacer finds the spot and
## RappelView draws the ropes.

## Every PC: the full rope list changed. Each: {"top": Vector3 (world, the hook), "bottom": float (world y)}.
signal ropes_changed(ropes: Array[Dictionary])

@export var config: RappelConfig

var ropes: Array[Dictionary] = []


## True if the team bought the rappel hooks.
func has_hooks() -> bool:
	return GameSession.upgrades != null and GameSession.upgrades.is_owned(config.upgrade)


## Asks to hang a rope from a hook at `top` down to world height `bottom_y`. Anyone may call.
func request_place_rope(top: Vector3, bottom_y: float) -> void:
	if Net.is_host():
		_apply_place_rope(Net.local_peer_id(), top, bottom_y)
	else:
		_rpc_place_rope.rpc_id(Net.HOST_PEER_ID, top, bottom_y)


## Asks to pull rope `index` up. Anyone may call.
func request_remove_rope(index: int) -> void:
	if Net.is_host():
		_apply_remove_rope(index)
	else:
		_rpc_remove_rope.rpc_id(Net.HOST_PEER_ID, index)


## Every PC, when a new pit is built: no ropes (a save or the host's data may follow).
func reset_for_new_pit() -> void:
	_on_ropes_applied([] as Array[Dictionary])


## Save / late-join data.
func get_snapshot() -> Dictionary:
	return {"ropes": ropes.duplicate(true)}


## Restores get_snapshot() data.
func load_snapshot(data: Dictionary) -> void:
	var list: Array[Dictionary] = []
	var saved: Array = data.get("ropes", [])
	list.assign(saved)
	_on_ropes_applied(list)


## Lines for the debug overlay's rappel panel.
func debug_lines() -> PackedStringArray:
	var lines: PackedStringArray = PackedStringArray([
		"hooks %s, ropes %d / %d, speed %.1f m/s" % ["owned" if has_hooks() else "not bought",
			ropes.size(), config.max_ropes, config.climb_speed]])
	for rope: Dictionary in ropes:
		var top: Vector3 = rope["top"]
		var bottom: float = rope["bottom"]
		lines.append("  hook %s, %.1f m long" % [top.snapped(Vector3.ONE * 0.1), top.y - bottom])
	return lines


@rpc("any_peer", "call_remote", "reliable")
func _rpc_place_rope(top: Vector3, bottom_y: float) -> void:
	if Net.is_host():
		_apply_place_rope(multiplayer.get_remote_sender_id(), top, bottom_y)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_remove_rope(index: int) -> void:
	if Net.is_host():
		_apply_remove_rope(index)


## HOST ONLY.
func _apply_place_rope(peer_id: int, top: Vector3, bottom_y: float) -> void:
	if not has_hooks():
		Net.notify_peer(peer_id, "Buy Rappel Hooks in the shop first.")
		return
	if top.y - bottom_y < config.min_drop:
		Net.notify_peer(peer_id, "Stand at the edge of a drop and look over it to hang a rope.")
		return
	if ropes.size() >= config.max_ropes:
		Net.notify_peer(peer_id, "All %d ropes are hanging. Press E on a hook to pull one up." % config.max_ropes)
		return
	var list: Array[Dictionary] = ropes.duplicate(true)
	list.append({"top": top, "bottom": bottom_y})
	_set_ropes(list)


## HOST ONLY.
func _apply_remove_rope(index: int) -> void:
	if index < 0 or index >= ropes.size():
		return
	var list: Array[Dictionary] = ropes.duplicate(true)
	list.remove_at(index)
	_set_ropes(list)


func _set_ropes(list: Array[Dictionary]) -> void:
	_on_ropes_applied(list)
	_on_ropes_applied_remote.rpc(list)


@rpc("authority", "call_remote", "reliable")
func _on_ropes_applied_remote(list: Array) -> void:
	var typed: Array[Dictionary] = []
	typed.assign(list)
	_on_ropes_applied(typed)


## Every PC.
func _on_ropes_applied(list: Array[Dictionary]) -> void:
	ropes = list
	ropes_changed.emit(ropes)
