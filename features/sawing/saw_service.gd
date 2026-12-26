class_name SawService
extends Node
## Authority for saw lines (Avery 2026-12-19): a player draws a line on the
## ice with a saw (SawDrawer) and the saw cuts a groove along it, saw_depth
## deep, into the pit or into a loose block. Grooves that wall a piece of
## ice in set it free as an ice block (PitBlockFinder, IceBlockService).
## request_saw_line() -> _apply_saw_line() (host: checks the tool, the
## line's length and the saw's speed) -> _on_saw_applied() on every PC
## (same grooves, same blocks, same ids everywhere). The groove itself is
## lost as sawdust; crumbs (tiny freed pieces and thin scraps) and every
## freed block that fits go into the sawing player's pack. Finds hear about
## each groove through IceService.announce_carve(), so a saw that hits one
## damages it.
## Must NOT do carving math (SawLine, PitTerrain, IceBlock) or change money.

## Every PC: a line was cut (pit-space points; block_id -1 = into the pit).
signal line_cut(points: PackedVector3Array, block_id: int, by_peer: int)

@export var config: SawConfig

var blocks: IceBlockService = null
var total_lines: int = 0
## Debug overlay: what the last cut did.
var last_line: String = "none yet"

var _terrain: PitTerrain = null
var _last_cut_msec: Dictionary[int, int] = {}


## The pit's ice and the blocks service. Called by the level.
func setup(terrain: PitTerrain, p_blocks: IceBlockService) -> void:
	_terrain = terrain
	blocks = p_blocks


## Width of every groove (m).
func kerf() -> float:
	return config.kerf_cells * _terrain.cell_size()


## Metres of line `tool` cuts per second at `at_world`: slower in harder ice.
## Loose blocks (block_id >= 0) cut at the saw's own speed.
func speed_at(tool: ToolDefinition, at_world: Vector3, block_id: int) -> float:
	return tool.saw_speed / (_terrain.hardness_at(_terrain.to_local(at_world)) if block_id < 0 else 1.0)


## Asks to saw along a drawn line (world points and the surface normals
## under them) with a saw, into block `block_id` or the pit (-1). Anyone may call.
func request_saw_line(points_world: PackedVector3Array, normals_world: PackedVector3Array,
		tool_id: StringName, block_id: int = -1) -> void:
	if Net.is_host():
		_apply_saw_line(Net.local_peer_id(), points_world, normals_world, tool_id, block_id)
	else:
		_rpc_saw_line.rpc_id(Net.HOST_PEER_ID, points_world, normals_world, tool_id, block_id)


## HOST ONLY: cuts a line in pit space with `tool_id`, skipping the speed
## check (cheats and tests).
func host_saw_exact(points: PackedVector3Array, into: Vector3, tool_id: StringName, block_id: int = -1) -> Dictionary:
	assert(Net.is_host())
	var tool: ToolDefinition = ToolCatalog.get_tool(tool_id)
	var data: Dictionary = _line_data(points, into, tool, block_id)
	var out: Dictionary = _on_saw_applied(data, Net.local_peer_id())
	_on_saw_applied_remote.rpc(data, Net.local_peer_id())
	_credit(Net.local_peer_id(), out)
	return out


## Lines for the debug overlay's saw panel.
func debug_lines() -> PackedStringArray:
	return PackedStringArray(["lines cut: %d, groove %.1f cm" % [total_lines, kerf() * 100.0],
		"last: %s" % last_line]) + blocks.debug_lines()


@rpc("any_peer", "call_remote", "reliable")
func _rpc_saw_line(points_world: PackedVector3Array, normals_world: PackedVector3Array, tool_id: StringName,
		block_id: int) -> void:
	if Net.is_host():
		_apply_saw_line(multiplayer.get_remote_sender_id(), points_world, normals_world, tool_id, block_id)


## HOST ONLY. Checks a drawn line and sends the cut to every PC.
func _apply_saw_line(peer_id: int, points_world: PackedVector3Array, normals_world: PackedVector3Array,
		tool_id: StringName, block_id: int) -> void:
	var tool: ToolDefinition = ToolCatalog.get_tool(tool_id)
	if tool == null or not tool.cuts_lines() or not GameSession.upgrades.owns_tool(tool_id) or points_world.is_empty():
		return
	if block_id >= 0 and blocks.get_block(block_id) == null:
		return
	var points: PackedVector3Array = PackedVector3Array()
	for p: Vector3 in points_world:
		points.append(_terrain.to_local(p))
	var into: Vector3 = (_terrain.global_basis.inverse() * SawLine.into_from(normals_world)).normalized()
	var length: float = SawLine.length(points)
	if length > config.max_line_length * 1.05:
		return
	var now: int = Time.get_ticks_msec()
	# The saw needs length / speed_at() seconds; allow some slack for the network.
	if now - _last_cut_msec.get(peer_id, -100000) < int(length / speed_at(tool, points_world[0], block_id) * 700.0):
		return
	_last_cut_msec[peer_id] = now
	var data: Dictionary = _line_data(points, into, tool, block_id)
	var out: Dictionary = _on_saw_applied(data, peer_id)
	_on_saw_applied_remote.rpc(data, peer_id)
	_credit(peer_id, out)
	_tell(peer_id, out, data)


func _line_data(points: PackedVector3Array, into: Vector3, tool: ToolDefinition, block_id: int) -> Dictionary:
	var stats: Dictionary[StringName, float] = GameSession.upgrades.get_tool_stats(tool)
	# Bottom from the line as drawn, before it is straightened (B-042).
	var line: PackedVector3Array = SawLine.flatten(points, into, config.dip_tolerance)
	if block_id < 0:  # into the pit: ends that stop just short of a groove reach it
		line = SawLine.snap_ends(line, into, tool.saw_depth * 0.5, config.end_snap, _terrain.cell_size(),
				func(p: Vector3) -> bool: return _terrain.sample(p) > 0.0)
	return {"p": SawLine.simplify(line, config.simplify_tolerance), "n": into, "d": tool.saw_depth,
		"bottom": SawLine.bottom_of(points, into, tool.saw_depth),
		"t": tool.tier, "b": block_id, "i": stats[StatIds.SPECIMEN_IMPACT],
		"full": blocks.blocks.size() >= config.max_blocks}


@rpc("authority", "call_remote", "reliable")
func _on_saw_applied_remote(data: Dictionary, peer_id: int) -> void:
	_on_saw_applied(data, peer_id)


## Every PC: cut the line into the local ice and make the same blocks.
## Returns litres and value litres of the grooves and crumbs, blocked
## points and the new blocks' litres ("new").
func _on_saw_applied(data: Dictionary, peer_id: int) -> Dictionary:
	var t0: int = Time.get_ticks_usec()
	var points: PackedVector3Array = data["p"]
	var into: Vector3 = data["n"]
	var block_id: int = data["b"]
	var bottom: float = data.get("bottom", SawLine.bottom_of(points, into, data["d"] as float))
	var slots: Array[SawSlot] = SawLine.slots(points, into, bottom, config.lift, kerf() * 0.5)
	var known: Array[int] = blocks.blocks.keys()
	var out: Dictionary = {}
	if block_id < 0:
		var max_litres: float = config.crumb_max_litres if data.get("full", false) else config.max_block_litres
		var cut: Dictionary = _terrain.saw_line(slots, into, bottom, data["t"] as int, config.search_margin, max_litres,
				config.sliver_cells)
		var grooves: IceCarveResult = cut["cut"]
		var pieces: Array[Dictionary] = []
		pieces.assign(cut["pieces"] as Array)
		out = blocks.add_pieces(pieces)
		var slivers: Vector2 = cut["slivers"]  # swept up with the crumbs
		out["crumbs"] = (out["crumbs"] as float) + slivers.x
		out["crumb_value"] = (out["crumb_value"] as float) + slivers.y
		out["cut"] = grooves.litres
		out["cut_value"] = grooves.value_litres
		out["blocked"] = grooves.blocked_points
		for slot: SawSlot in slots:
			GameSession.ice.announce_carve(_op_for(slot, data), grooves, peer_id)
	else:
		out = blocks.saw_block(block_id, slots)
		out["cut_value"] = (out["cut"] as float) * (out["rate"] as float)
		out["blocked"] = 0
	var made: Array[float] = []
	var made_ids: Array[int] = []
	for id: int in blocks.blocks:
		if not known.has(id):
			made.append(blocks.blocks[id].litres)
			made_ids.append(id)
	out["new"] = made
	out["new_ids"] = made_ids
	total_lines += 1
	last_line = "%d grooves, %.1f L cut, %d blocks freed, %.0f ms" % [slots.size(), out["cut"], made.size(),
		(Time.get_ticks_usec() - t0) / 1000.0]
	line_cut.emit(points, block_id, peer_id)
	return out


# HOST: crumbs go into the sawing player's pack (the groove is sawdust:
# crediting it filled a pack with one cut, so no room was left for the
# block), then every freed block that fits, smallest first (Avery
# 2026-12-20: blocks go straight into the pack). out["collected"] /
# out["left"]: how many went in and how many stay on the floor.
func _credit(peer_id: int, out: Dictionary) -> void:
	var litres: float = out["crumbs"]
	if litres > 0.0 and not GameSession.inventory.is_full(peer_id):
		GameSession.inventory.host_add_ice(peer_id, litres, out["crumb_value"] as float)
	var ids: Array[int] = []
	ids.assign(out["new_ids"] as Array)
	ids.sort_custom(func(a: int, b: int) -> bool: return blocks.get_block(a).litres < blocks.get_block(b).litres)
	var collected: float = 0.0
	var left: int = 0
	for id: int in ids:
		var block_litres: float = blocks.get_block(id).litres
		if blocks.host_collect(peer_id, id):
			collected += block_litres
		else:
			left += 1
	out["collected"] = collected
	out["left"] = left


# HOST: tells the player what the cut did (blocked, or blocks came free).
func _tell(peer_id: int, out: Dictionary, data: Dictionary) -> void:
	var made: Array[float] = out["new"]
	if (out["cut"] as float) <= 0.0 and (out["blocked"] as int) > 0:
		var result: IceCarveResult = IceCarveResult.new()
		result.blocked_points = out["blocked"]
		var start: Vector3 = (data["p"] as PackedVector3Array)[0]
		var why: String = _terrain.blocked_message(_op_for(SawSlot.create(start, start, data["n"] as Vector3,
				0.0, 0.1, 0.01), data), result)
		if why != "":
			Net.notify_peer(peer_id, why)
		return
	if made.is_empty():
		return
	var left: int = out["left"]
	var into_pack: String = "%d block%s (%s) went into your pack." % [made.size() - left,
			"" if made.size() - left == 1 else "s", IceWeight.tag(out["collected"] as float)]
	if left == 0:
		Net.notify_peer(peer_id, into_pack)
	elif left == made.size():
		Net.notify_peer(peer_id, "You cut %s free, but your pack is too full. Press E on %s once there's room." % [
			"a block" if left == 1 else "%d blocks" % left, "it" if left == 1 else "them"])
	else:
		Net.notify_peer(peer_id, "%s %d didn't fit: press E on them once there's room." % [into_pack, left])


# A groove described as a carve op for the finds and effects that listen to
# IceService (a beam along the line that also sweeps down to the bottom).
func _op_for(slot: SawSlot, data: Dictionary) -> CarveOp:
	var op: CarveOp = CarveOp.create((slot.a + slot.b) * 0.5, slot.half_kerf, 0.0, 0, data["i"] as float,
			slot.half_kerf + 0.02)
	op.tier = data["t"] as int
	op.length = maxf(slot.length(), 0.001)
	op.axis = (slot.b - slot.a).normalized() if slot.length() > 0.0 else Vector3.RIGHT
	op.sweep = slot.into * maxf(slot.bottom - op.center.dot(slot.into), 0.0)
	return op
