class_name MachineService
extends BucketLift
## Host authority for the pit machines: ladders the team placed, the ice
## compactor (presses the ice in your pack so it takes less space), and the
## bucket lift (its half is in BucketLift).
## Follows request_* -> _apply_* (host) -> _on_*_applied (every PC).
## Must NOT change money or packs except through EconomyService/InventoryService host_* calls.

## Every PC: the full ladder list changed. Each: {"pos": Vector3 (world, foot), "yaw": float, "height": float}.
signal ladders_changed(ladders: Array[Dictionary])
## Every PC: the compactor moved. placed = false means it isn't placed.
signal compactor_changed(placed: bool, pos: Vector3, yaw: float)

var ladders: Array[Dictionary] = []
var compactor_placed: bool = false
var compactor_pos: Vector3 = Vector3.ZERO
var compactor_yaw: float = 0.0


## True once the Ice Compactor upgrade is bought.
func has_compactor() -> bool:
	return GameSession.owns(config.compactor_upgrade)


## How tall a ladder standing at `foot` (world) is: up past the ice surface.
func ladder_height(foot: Vector3) -> float:
	return surface_world_y + config.ladder_top_extra - foot.y


## Why a ladder can't stand at `foot`, or "". Every PC.
func ladder_refusal(foot: Vector3) -> String:
	return "Ladders go down in the pit: point at the bottom of a wall." if ladder_height(foot) < config.ladder_min_height else ""


## HOST ONLY: a ladder's blueprint was filled with ice (MachineKinds).
func host_build_ladder(foot: Vector3, yaw: float) -> void:
	assert(Net.is_host())
	_apply_build_ladder(foot, yaw)


## HOST ONLY: the compactor's blueprint was filled with ice. There is one:
## building it again moves it.
func host_build_compactor(pos: Vector3, yaw: float) -> void:
	assert(Net.is_host())
	_apply_build_compactor(pos, yaw)


## Player ladders standing (bear ladders don't count toward max_ladders).
func player_ladder_count() -> int:
	var count: int = 0
	for ladder: Dictionary in ladders:
		if not ladder.get("bear", false):
			count += 1
	return count


## HOST ONLY. A hauler bear stands a ladder `height` m tall at `foot` (world)
## so it can climb down to a digger. Replaces a bear ladder already within
## 1 m of it that reaches up to the same place. False if all max_bear_ladders are up.
func host_place_bear_ladder(foot: Vector3, yaw: float, height: float) -> bool:
	assert(Net.is_host())
	return _apply_place_bear_ladder(foot, yaw, height)


## Asks to take ladder `index` down. Anyone may call.
func request_remove_ladder(index: int) -> void:
	if Net.is_host():
		_apply_remove_ladder(index)
	else:
		_rpc_remove_ladder.rpc_id(Net.HOST_PEER_ID, index)


## Asks to press the ice in your pack. Anyone may call.
func request_compact() -> void:
	if Net.is_host():
		_apply_compact(Net.local_peer_id())
	else:
		_rpc_compact.rpc_id(Net.HOST_PEER_ID)


## Every PC, when a new pit is built: no ladders, compactor not placed,
## bucket empty at the bottom (a save or the host's data may follow).
func reset_for_new_pit() -> void:
	_on_ladders_applied([] as Array[Dictionary])
	_on_compactor_applied(false, Vector3.ZERO, 0.0)
	_reset_bucket()


## Save / late-join data (the bucket is saved empty at the bottom).
func get_snapshot() -> Dictionary:
	return {"ladders": ladders.duplicate(true), "compactor": compactor_placed,
		"compactor_pos": compactor_pos, "compactor_yaw": compactor_yaw}


## Restores get_snapshot() data.
func load_snapshot(data: Dictionary) -> void:
	var list: Array[Dictionary] = []
	var saved: Array = data.get("ladders", [])
	list.assign(saved)
	_on_ladders_applied(list)
	var placed: bool = data.get("compactor", false)
	var pos: Vector3 = data.get("compactor_pos", Vector3.ZERO)
	var yaw: float = data.get("compactor_yaw", 0.0)
	_on_compactor_applied(placed, pos, yaw)
	_reset_bucket()


## Lines for the debug overlay's machines panel.
func debug_lines() -> PackedStringArray:
	return PackedStringArray([
		"ladders %d / %d (+%d by bears)" % [player_ladder_count(), config.max_ladders, ladders.size() - player_ladder_count()],
		_bucket_debug_line(),
		"compactor %s %s" % ["owned" if has_compactor() else "not bought",
			("at %s" % compactor_pos.snapped(Vector3.ONE * 0.1)) if compactor_placed else "(not placed)"],
	])


@rpc("any_peer", "call_remote", "reliable")
func _rpc_remove_ladder(index: int) -> void:
	if Net.is_host():
		_apply_remove_ladder(index)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_compact() -> void:
	if Net.is_host():
		_apply_compact(multiplayer.get_remote_sender_id())


## HOST ONLY. The only place players' ladders go up.
func _apply_build_ladder(foot: Vector3, yaw: float) -> void:
	var list: Array[Dictionary] = ladders.duplicate(true)
	list.append({"pos": foot, "yaw": yaw, "height": ladder_height(foot)})
	_set_ladders(list)


## HOST ONLY. The only place bear ladders go up.
func _apply_place_bear_ladder(foot: Vector3, yaw: float, height: float) -> bool:
	var list: Array[Dictionary] = ladders.duplicate(true)
	var bear_count: int = 0
	for i: int in range(list.size() - 1, -1, -1):
		if not list[i].get("bear", false):
			continue
		var at: Vector3 = list[i]["pos"]
		var old_top: float = at.y + (list[i]["height"] as float)
		if Vector2(at.x - foot.x, at.z - foot.z).length() < 1.0 and absf(old_top - (foot.y + height)) < 1.0:
			list.remove_at(i)  # a longer ladder up to the same place (a staircase's ladders stay)
		else:
			bear_count += 1
	if bear_count >= config.max_bear_ladders:
		return false
	list.append({"pos": foot, "yaw": yaw, "height": height, "bear": true})
	_set_ladders(list)
	return true


## HOST ONLY.
func _apply_remove_ladder(index: int) -> void:
	if index < 0 or index >= ladders.size():
		return
	var list: Array[Dictionary] = ladders.duplicate(true)
	list.remove_at(index)
	_set_ladders(list)


## HOST ONLY.
func _apply_build_compactor(pos: Vector3, yaw: float) -> void:
	_on_compactor_applied(true, pos, yaw)
	_on_compactor_applied_remote.rpc(true, pos, yaw)


## HOST ONLY.
func _apply_compact(peer_id: int) -> void:
	if not has_compactor():
		return
	var freed: float = GameSession.inventory.host_compact(peer_id, _stat(StatIds.COMPACT_RATIO, config.compact_ratio))
	if freed > 0.01:
		Net.notify_peer(peer_id, "Compacted your ice: %s of space freed." % IceWeight.tag(freed))
	else:
		Net.notify_peer(peer_id, "Nothing to compact. Chip some fresh ice first.")


func _set_ladders(list: Array[Dictionary]) -> void:
	_on_ladders_applied(list)
	_on_ladders_applied_remote.rpc(list)


@rpc("authority", "call_remote", "reliable")
func _on_ladders_applied_remote(list: Array) -> void:
	var typed: Array[Dictionary] = []
	typed.assign(list)
	_on_ladders_applied(typed)


@rpc("authority", "call_remote", "reliable")
func _on_compactor_applied_remote(placed: bool, pos: Vector3, yaw: float) -> void:
	_on_compactor_applied(placed, pos, yaw)


## Every PC.
func _on_ladders_applied(list: Array[Dictionary]) -> void:
	ladders = list
	ladders_changed.emit(ladders)


## Every PC.
func _on_compactor_applied(placed: bool, pos: Vector3, yaw: float) -> void:
	compactor_placed = placed
	compactor_pos = pos
	compactor_yaw = yaw
	compactor_changed.emit(placed, pos, yaw)
