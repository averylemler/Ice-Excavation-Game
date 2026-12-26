class_name IceService
extends Node
## Authority for carving: decides whether a hit is allowed, creates the
## deterministic CarveOp, applies it on every PC, and credits the litres to
## the player's pack (heat tools: melt water, kept only with a Water
## Canister). Works with any IceTerrain (in the game: PitTerrain).
## Must NOT do carving math (IceVolume/CarveBrush/PitVolume) or change money.

## Emitted on EVERY peer after a carve is applied to the local ice.
## result.litres = the chip, result.loose_litres = small free pieces collected with it.
signal carve_applied(op: CarveOp, result: IceCarveResult, by_peer: int)

## The ice this service controls (PitTerrain). Set in the level scene.
@export var block: IceTerrain

var total_carves: int = 0

var _next_seed: int = 1
var _last_swing_msec: Dictionary[int, int] = {}
## Peers already told that their melt water drains away (told once per session).
var _told_drain: Dictionary[int, bool] = {}


## Removes a find's own space from the ice (all PCs, deterministic).
func hollow_out(specimen: Specimen) -> void:
	for part: Dictionary in specimen.cavity_parts():
		var center: Vector3 = part["center"]
		var reach: float = part["reach"]
		var distance: Callable = part["distance"]
		block.subtract_shape(center, Vector3.ONE * reach, distance)


## Starts counting carves from zero (a fresh block or pit).
func reset_counters() -> void:
	block.rebuild_soon()
	_next_seed = 1
	total_carves = 0


## Asks to hit the ice with a tool. Anyone may call (usually ToolUser).
## hit_world / aim_world are in world space. The host checks the team owns the tool.
func request_carve(hit_world: Vector3, aim_world: Vector3, tool_id: StringName) -> void:
	if Net.is_host():
		_apply_carve(Net.local_peer_id(), hit_world, aim_world, tool_id)
	else:
		_rpc_request_carve.rpc_id(Net.HOST_PEER_ID, hit_world, aim_world, tool_id)


## True if the team owns the Water Canister (heat tools keep their melt water).
func has_water_canister() -> bool:
	return GameSession.stat(StatIds.WATER_CANISTER, 0.0) >= 0.5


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


## HOST ONLY: a machine (an Ice Robot) cuts the ice with `op` (its seed is set
## here). Applied on every PC like a tool chip; the caller decides where the
## litres go. Called from AutomationService._apply_* only.
func host_machine_carve(op: CarveOp) -> IceCarveResult:
	assert(Net.is_host())
	op.seed = _next_seed
	_next_seed += 1
	return _broadcast(op, 0)


## Every PC: tells everyone listening to carve_applied (finds, effects,
## milestones) about ice another system cut, one op per groove of a saw
## line (SawService._on_saw_applied). Changes no ice itself.
func announce_carve(op: CarveOp, result: IceCarveResult, peer_id: int) -> void:
	total_carves += 1
	carve_applied.emit(op, result, peer_id)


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
	var keeps_water: bool = has_water_canister()
	# A full pack never stops the tool (so nobody gets stuck); it only stops
	# collecting. See DECISIONS 2026-12-20 "Tools work with a full pack".
	var collects: bool = not tool.melts or keeps_water
	var pack_was_full: bool = GameSession.inventory.is_full(peer_id)
	_last_swing_msec[peer_id] = now
	# Chips smaller than the ice grid can't show, so tiny tools are clamped up
	# on coarse (big) blocks. See DECISIONS "Tool ladder".
	var local_hit: Vector3 = block.to_local(hit_world)
	# Harder ice (deeper layers) comes off in smaller chips.
	var size: float = IceTerrain.chip_scale(block.hardness_at(local_hit))
	var beam: float = tool.beam_length * size
	var radius: float = maxf(stats[StatIds.BRUSH_RADIUS] * size, block.min_chip_radius())
	var local_aim: Vector3 = (block.global_basis.inverse() * aim_world).normalized()
	# Beam tools: the capsule starts at the hit and runs its length into the ice.
	var center: Vector3 = local_hit + local_aim * (radius * tool.bite_depth_ratio + beam * 0.5)
	var op: CarveOp = CarveOp.create(center, radius, stats[StatIds.ROUGHNESS], _next_seed,
			stats[StatIds.SPECIMEN_IMPACT], radius * stats[StatIds.DAMAGE_CORE])
	op.tier = tool.tier
	op.melt = tool.melts
	op.length = beam
	op.axis = local_aim
	op.blend = block.chip_blend(radius)
	op.smooth_passes = block.chip_smooth_passes()
	_next_seed += 1
	var result: IceCarveResult = _broadcast(op, peer_id)
	if result.total_litres() > 0.0:
		if collects and pack_was_full:
			GameSession.inventory.host_warn_full(peer_id)
		elif not tool.melts:  # big late tools keep only pack_share of their chip (DECISIONS 2026-12-20)
			GameSession.inventory.host_add_ice(peer_id, result.total_litres() * tool.pack_share,
					result.value_litres * tool.pack_share)
		elif keeps_water:
			GameSession.inventory.host_add_ice(peer_id, result.total_litres(), result.value_litres * tool.water_value_ratio)
		elif not _told_drain.get(peer_id, false):
			_told_drain[peer_id] = true
			Net.notify_peer(peer_id, "The melt water drains away. Buy a Water Canister to keep it.")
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
