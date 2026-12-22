class_name MachineService
extends Node
## Host authority for the pit machines: ladders the team placed, the bucket
## lift (load a pack at the bottom, it rides up and sells itself), and the
## ice compactor (presses the ice in your pack so it takes less space).
## Follows request_* -> _apply_* (host) -> _on_*_applied (every PC).
## Must NOT change money or packs except through EconomyService/InventoryService host_* calls.

## Every PC: the full ladder list changed. Each: {"pos": Vector3 (world, foot), "yaw": float, "height": float}.
signal ladders_changed(ladders: Array[Dictionary])
## Every PC: bucket state. phase: 0 waiting at the bottom, 1 going up, 2 coming down.
signal bucket_changed(litres: float, phase: int, seconds: float)
## Every PC: the compactor moved. placed = false means it isn't placed.
signal compactor_changed(placed: bool, pos: Vector3, yaw: float)

enum Phase { BOTTOM, UP, DOWN }

@export var config: MachineConfig

var ladders: Array[Dictionary] = []
var bucket_litres: float = 0.0
var bucket_phase: int = Phase.BOTTOM
var compactor_placed: bool = false
var compactor_pos: Vector3 = Vector3.ZERO
var compactor_yaw: float = 0.0

## World height of the ice surface (ladders reach above it). Set by the level.
var surface_world_y: float = 0.0
## Metres from the surface down to where the bucket rests. Set by the level
## from the ice on every PC (same everywhere).
var bucket_depth: float = 0.0
## World point on the ice surface under the lift's arm. Set by the level.
var lift_world: Vector3 = Vector3.ZERO

var _bucket_value: float = 0.0
var _bucket_rate: float = -1.0  # host: the ice layer's own value per litre (blocks), or -1
var _bucket_by_bear: bool = false  # host: a bear's load sells without a message
var _phase_left: float = 0.0  # host only


func _process(delta: float) -> void:
	if not Net.is_host() or bucket_phase == Phase.BOTTOM:
		return
	_phase_left -= delta
	if _phase_left > 0.0:
		return
	if bucket_phase == Phase.UP:
		var dollars: int = GameSession.economy.host_sell_ice(_bucket_value, &"lift", bucket_litres, _bucket_rate)
		for peer: int in (Net.get_peers() if not _bucket_by_bear else ([] as Array[int])):
			Net.notify_peer(peer, "The bucket lift sold %s of ice for $%d" % [IceWeight.tag(bucket_litres), dollars])
		_set_bucket(0.0, 0.0, Phase.DOWN, trip_seconds())
	else:
		_set_bucket(0.0, 0.0, Phase.BOTTOM, 0.0)


## Seconds for one trip at the current depth (winch upgrades: stat lift_trip).
func trip_seconds() -> float:
	return (config.trip_base_seconds + config.trip_seconds_per_metre * bucket_depth) * _stat(StatIds.LIFT_TRIP, 1.0)


## Litres the bucket holds (Bigger Bucket: stat bucket_capacity).
func bucket_capacity() -> float:
	return _stat(StatIds.BUCKET_CAPACITY, config.bucket_capacity)


func _stat(stat: StringName, base: float) -> float:
	return GameSession.stat(stat, base)


## True if the team bought the lift / the compactor.
func has_lift() -> bool:
	return GameSession.owns(config.lift_upgrade)


## True once the Ice Compactor upgrade is bought.
func has_compactor() -> bool:
	return GameSession.owns(config.compactor_upgrade)


## Asks to stand a ladder at a player's feet, facing yaw. Anyone may call.
func request_place_ladder(foot: Vector3, yaw: float) -> void:
	if Net.is_host():
		_apply_place_ladder(Net.local_peer_id(), foot, yaw)
	else:
		_rpc_place_ladder.rpc_id(Net.HOST_PEER_ID, foot, yaw)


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


## Asks to tip your pack into the bucket and send it up. Anyone may call.
func request_load_bucket() -> void:
	if Net.is_host():
		_apply_load_bucket(Net.local_peer_id())
	else:
		_rpc_load_bucket.rpc_id(Net.HOST_PEER_ID)


## World position under the lift's rope where the bucket rests.
func bucket_world() -> Vector3:
	return Vector3(lift_world.x, surface_world_y - bucket_depth, lift_world.z)


## HOST ONLY. A hauler bear tips up to `litres` (worth `value`, `rate`: see
## EconomyService.host_sell_ice) into the waiting bucket and sends it up.
## Returns the litres that fit, 0 while the bucket is away.
func host_load_bucket(litres: float, value: float, rate: float) -> float:
	assert(Net.is_host())
	if bucket_phase != Phase.BOTTOM or litres <= 0.01:
		return 0.0
	var take: float = minf(litres, bucket_capacity())
	_apply_send_bucket(take, value * take / litres, rate, true)
	return take


## Asks to put the compactor at a spot (moves it if already placed). Anyone may call.
func request_place_compactor(pos: Vector3, yaw: float) -> void:
	if Net.is_host():
		_apply_place_compactor(Net.local_peer_id(), pos, yaw)
	else:
		_rpc_place_compactor.rpc_id(Net.HOST_PEER_ID, pos, yaw)


## Asks to press the ice in your pack. Anyone may call.
func request_compact() -> void:
	if Net.is_host():
		_apply_compact(Net.local_peer_id())
	else:
		_rpc_compact.rpc_id(Net.HOST_PEER_ID)


## Every PC, when a new pit is built: no ladders, compactor not placed,
## bucket empty at the bottom (a save or the host's data may follow).
func reset_for_new_pit() -> void:
	_phase_left = 0.0
	_bucket_value = 0.0
	_on_ladders_applied([] as Array[Dictionary])
	_on_compactor_applied(false, Vector3.ZERO, 0.0)
	_on_bucket_applied(0.0, Phase.BOTTOM, 0.0)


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
	_on_bucket_applied(0.0, Phase.BOTTOM, 0.0)


## Lines for the debug overlay's machines panel.
func debug_lines() -> PackedStringArray:
	return PackedStringArray([
		"ladders %d / %d (+%d by bears)" % [player_ladder_count(), config.max_ladders, ladders.size() - player_ladder_count()],
		"lift %s: bucket %.0f L, phase %s, depth %.1f m, trip %.1f s" % [
			"owned" if has_lift() else "not bought", bucket_litres, Phase.keys()[bucket_phase], bucket_depth, trip_seconds()],
		"compactor %s %s" % ["owned" if has_compactor() else "not bought",
			("at %s" % compactor_pos.snapped(Vector3.ONE * 0.1)) if compactor_placed else "(not placed)"],
	])


@rpc("any_peer", "call_remote", "reliable")
func _rpc_place_ladder(foot: Vector3, yaw: float) -> void:
	if Net.is_host():
		_apply_place_ladder(multiplayer.get_remote_sender_id(), foot, yaw)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_remove_ladder(index: int) -> void:
	if Net.is_host():
		_apply_remove_ladder(index)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_load_bucket() -> void:
	if Net.is_host():
		_apply_load_bucket(multiplayer.get_remote_sender_id())


@rpc("any_peer", "call_remote", "reliable")
func _rpc_place_compactor(pos: Vector3, yaw: float) -> void:
	if Net.is_host():
		_apply_place_compactor(multiplayer.get_remote_sender_id(), pos, yaw)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_compact() -> void:
	if Net.is_host():
		_apply_compact(multiplayer.get_remote_sender_id())


## HOST ONLY.
func _apply_place_ladder(peer_id: int, foot: Vector3, yaw: float) -> void:
	var height: float = surface_world_y + config.ladder_top_extra - foot.y
	if height < config.ladder_min_height:
		Net.notify_peer(peer_id, "Ladders go down in the pit: stand at the bottom of a wall.")
		return
	if player_ladder_count() >= config.max_ladders:
		Net.notify_peer(peer_id, "All %d ladders are in use. Press E on one to take it down." % config.max_ladders)
		return
	var list: Array[Dictionary] = ladders.duplicate(true)
	list.append({"pos": foot, "yaw": yaw, "height": height})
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


## HOST ONLY. Moves the caller's ice into the bucket and starts the trip up.
func _apply_load_bucket(peer_id: int) -> void:
	if not has_lift():
		Net.notify_peer(peer_id, "Buy the Bucket Lift in the shop first.")
		return
	if bucket_phase != Phase.BOTTOM:
		Net.notify_peer(peer_id, "The bucket is on its way. Wait for it to come back down.")
		return
	var have: float = GameSession.inventory.get_litres(peer_id)
	if have <= 0.01:
		Net.notify_peer(peer_id, "Your pack is empty.")
		return
	var take: float = minf(have, bucket_capacity())
	var value: float = GameSession.inventory.get_value(peer_id) * take / have
	GameSession.inventory.host_remove_ice(peer_id, take)
	_apply_send_bucket(take, value, -1.0, false)
	Net.notify_peer(peer_id, "Bucket loaded with %s. Up it goes!" % IceWeight.tag(take))


## HOST ONLY. The only place a loaded bucket starts its way up.
func _apply_send_bucket(litres: float, value: float, rate: float, by_bear: bool) -> void:
	_bucket_rate = rate
	_bucket_by_bear = by_bear
	_set_bucket(litres, value, Phase.UP, trip_seconds())


## HOST ONLY.
func _apply_place_compactor(peer_id: int, pos: Vector3, yaw: float) -> void:
	if not has_compactor():
		Net.notify_peer(peer_id, "Buy the Ice Compactor in the shop first.")
		return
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


func _set_bucket(litres: float, value: float, phase: int, seconds: float) -> void:
	_bucket_value = value
	_phase_left = seconds
	_on_bucket_applied(litres, phase, seconds)
	_on_bucket_applied_remote.rpc(litres, phase, seconds)


@rpc("authority", "call_remote", "reliable")
func _on_ladders_applied_remote(list: Array) -> void:
	var typed: Array[Dictionary] = []
	typed.assign(list)
	_on_ladders_applied(typed)


@rpc("authority", "call_remote", "reliable")
func _on_bucket_applied_remote(litres: float, phase: int, seconds: float) -> void:
	_on_bucket_applied(litres, phase, seconds)


@rpc("authority", "call_remote", "reliable")
func _on_compactor_applied_remote(placed: bool, pos: Vector3, yaw: float) -> void:
	_on_compactor_applied(placed, pos, yaw)


## Every PC.
func _on_ladders_applied(list: Array[Dictionary]) -> void:
	ladders = list
	ladders_changed.emit(ladders)


## Every PC.
func _on_bucket_applied(litres: float, phase: int, seconds: float) -> void:
	bucket_litres = litres
	bucket_phase = phase
	bucket_changed.emit(litres, phase, seconds)


## Every PC.
func _on_compactor_applied(placed: bool, pos: Vector3, yaw: float) -> void:
	compactor_placed = placed
	compactor_pos = pos
	compactor_yaw = yaw
	compactor_changed.emit(placed, pos, yaw)
