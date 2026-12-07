class_name IceService
extends Node
## Authority for carving: decides whether a hit is allowed, creates the
## deterministic CarveOp, applies it on every PC, and credits the litres to
## the player's pack. Works with any IceTerrain: the single block of the
## level mode (IceBlock) or the open pit (PitTerrain).
## Must NOT do carving math (IceVolume/CarveBrush/PitVolume) or change money.

## Emitted on EVERY peer after a carve is applied to the local ice.
## result.litres = the chip, result.loose_litres = small free pieces collected with it.
signal carve_applied(op: CarveOp, result: IceCarveResult, by_peer: int)

## The ice this service controls (IceBlock or PitTerrain). Set in the level scene.
@export var block: IceTerrain

var total_carves: int = 0

var _next_seed: int = 1
var _last_swing_msec: Dictionary[int, int] = {}


## Builds a fresh block and hollows out the specimen's space. Same result on
## every PC, so it is called locally everywhere (not networked).
## cell_size 0 = the default from the block's IceConfig.
func build_block(block_size: Vector3, cell_size: float, specimen: Specimen) -> void:
	var ice_block: IceBlock = block as IceBlock
	assert(ice_block != null, "build_block is for the single-block levels")
	ice_block.build(block_size, cell_size)
	hollow_out(specimen)
	reset_counters()


## Removes a find's own space from the ice (all PCs, deterministic).
func hollow_out(specimen: Specimen) -> void:
	for part: Dictionary in specimen.cavity_parts():
		var center: Vector3 = part["center"]
		var reach: float = part["reach"]
		var distance: Callable = part["distance"]
		block.subtract_shape(center, reach, distance)


## Starts counting carves from zero (a fresh block or pit).
func reset_counters() -> void:
	block.rebuild_all_now()
	_next_seed = 1
	total_carves = 0


## Asks to hit the ice with a tool. Anyone may call (usually ToolUser).
## hit_world / aim_world are in world space. The host checks the team owns the tool.
func request_carve(hit_world: Vector3, aim_world: Vector3, tool_id: StringName) -> void:
	if Net.is_host():
		_apply_carve(Net.local_peer_id(), hit_world, aim_world, tool_id)
	else:
		_rpc_request_carve.rpc_id(Net.HOST_PEER_ID, hit_world, aim_world, tool_id)


## Save / late-join data.
func get_snapshot() -> Dictionary:
	return {"volume": block.to_bytes(), "next_seed": _next_seed, "carves": total_carves}


## Restores get_snapshot() data. Returns false if the data does not fit this block.
func load_snapshot(data: Dictionary) -> bool:
	var bytes: PackedByteArray = data.get("volume", PackedByteArray())
	if not block.load_bytes(bytes):
		Log.error(&"ice", "Saved ice does not match this block size; keeping fresh ice")
		return false
	_next_seed = data.get("next_seed", 1)
	total_carves = data.get("carves", 0)
	return true


## HOST ONLY: carves with an exact op, bypassing tools (cheat ice_carve_test).
func host_carve_exact(op: CarveOp) -> void:
	assert(Net.is_host())
	_broadcast(op, Net.local_peer_id())


## Lines for the debug overlay's ice panel.
func debug_lines() -> PackedStringArray:
	var lines: PackedStringArray = block.debug_lines()
	lines.append("carves applied: %d" % total_carves)
	return lines


## Client -> host.
@rpc("any_peer", "call_remote", "reliable")
func _rpc_request_carve(hit_world: Vector3, aim_world: Vector3, tool_id: StringName) -> void:
	if Net.is_host():
		_apply_carve(multiplayer.get_remote_sender_id(), hit_world, aim_world, tool_id)


## HOST ONLY. Validates a hit and turns it into a CarveOp.
func _apply_carve(peer_id: int, hit_world: Vector3, aim_world: Vector3, tool_id: StringName) -> void:
	var tool: ToolDefinition = ToolCatalog.get_tool(tool_id)
	if tool == null or not GameSession.upgrades.owns_tool(tool_id):
		return
	var stats: Dictionary[StringName, float] = GameSession.upgrades.get_tool_stats(tool)
	var now: int = Time.get_ticks_msec()
	# Allow a little timing slack for network jitter.
	if now - _last_swing_msec.get(peer_id, -100000) < int(stats[StatIds.SWING_COOLDOWN] * 800.0):
		return
	if GameSession.inventory.is_full(peer_id):
		Net.notify_peer(peer_id, "Pack full! Sell your ice at the crate.")
		return
	_last_swing_msec[peer_id] = now
	# Chips smaller than the ice grid can't show, so tiny tools are clamped up
	# on coarse (big) blocks. See DECISIONS "Tool ladder".
	var radius: float = maxf(stats[StatIds.BRUSH_RADIUS], block.min_chip_radius())
	var local_hit: Vector3 = block.to_local(hit_world)
	var local_aim: Vector3 = (block.global_basis.inverse() * aim_world).normalized()
	var center: Vector3 = local_hit + local_aim * radius * tool.bite_depth_ratio
	var op: CarveOp = CarveOp.create(center, radius, stats[StatIds.ROUGHNESS], _next_seed,
			stats[StatIds.SPECIMEN_IMPACT], radius * stats[StatIds.DAMAGE_CORE])
	op.tier = tool.tier
	_next_seed += 1
	var result: IceCarveResult = _broadcast(op, peer_id)
	if result.total_litres() > 0.0:
		GameSession.inventory.host_add_ice(peer_id, result.total_litres(), result.value_litres)
	else:
		var why: String = block.blocked_message(op, result)
		if why != "":
			Net.notify_peer(peer_id, why)


func _broadcast(op: CarveOp, peer_id: int) -> IceCarveResult:
	var result: IceCarveResult = _on_carve_applied(op, peer_id)
	_on_carve_applied_remote.rpc(op.to_dict(), peer_id)
	return result


## Host -> other peers.
@rpc("authority", "call_remote", "reliable")
func _on_carve_applied_remote(op_data: Dictionary, peer_id: int) -> void:
	_on_carve_applied(CarveOp.from_dict(op_data), peer_id)


## Every peer: carve the local copy of the ice and announce it.
func _on_carve_applied(op: CarveOp, peer_id: int) -> IceCarveResult:
	var result: IceCarveResult = block.carve(op)
	total_carves += 1
	Log.info(&"carve", "%s by peer %d removed %.2f L + %d loose pieces %.2f L" % [
		op, peer_id, result.litres, result.loose_pieces, result.loose_litres])
	carve_applied.emit(op, result, peer_id)
	return result
