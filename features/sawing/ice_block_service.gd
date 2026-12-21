class_name IceBlockService
extends Node
## The loose blocks of ice that saw cuts set free (IceBlock, pit space).
## Blocks rest where they were cut, or drop onto the ice or block below.
## A block up to SawConfig.carry_max_litres can be picked up into the pack
## (worth block_value_multiplier more than chipped ice); bigger ones must be
## sawn smaller first (SawService) or chipped down with any tool.
## Picking up and chipping follow request_* -> _apply_* (host) ->
## _on_*_applied (every PC). Saw cuts reach blocks only through SawService's
## _on_saw_applied (every PC), so every PC splits blocks the same way and
## gives the pieces the same ids. Saved as section "ice_blocks".
## Must NOT change money; packs only via InventoryService.host_add_ice.

## Every PC: a block appeared (cut free, a piece of a cut block, or loaded).
signal block_added(block: IceBlock)
## Every PC: a block is gone (picked up, cut into pieces, chipped away).
signal block_removed(id: int)
## Every PC: a block moved (dropped onto what is below it).
signal block_moved(block: IceBlock)

@export var config: SawConfig

var blocks: Dictionary[int, IceBlock] = {}

var _terrain: PitTerrain = null
var _next_id: int = 1
var _next_seed: int = 1
var _last_chip_msec: Dictionary[int, int] = {}


## The pit's ice (blocks rest on it). Called by the level.
func setup(terrain: PitTerrain) -> void:
	_terrain = terrain
	if GameSession.ice != null:
		GameSession.ice.carve_applied.connect(func(_op: CarveOp, result: IceCarveResult, _peer: int) -> void:
			settle_above(result.area))


## The block with this id, or null.
func get_block(id: int) -> IceBlock:
	return blocks.get(id, null)


## True if a block of `litres` can be picked up.
func can_carry(litres: float) -> bool:
	return litres <= config.carry_max_litres + 0.001


## Asks to pick block `id` up into the pack. Anyone may call.
func request_pick_up(id: int) -> void:
	if Net.is_host():
		_apply_pick_up(Net.local_peer_id(), id)
	else:
		_rpc_pick_up.rpc_id(Net.HOST_PEER_ID, id)


## Asks to hit block `id` with a chipping tool (world space). Anyone may call.
func request_chip(id: int, hit_world: Vector3, aim_world: Vector3, tool_id: StringName) -> void:
	if Net.is_host():
		_apply_chip(Net.local_peer_id(), id, hit_world, aim_world, tool_id)
	else:
		_rpc_chip.rpc_id(Net.HOST_PEER_ID, id, hit_world, aim_world, tool_id)


## Every PC (from SawService._on_saw_applied): pieces a cut took out of the
## pit become blocks. Returns {"crumbs": litres, "crumb_value": value litres}
## for the pieces too small to be blocks.
func add_pieces(pieces: Array[Dictionary]) -> Dictionary:
	var crumbs: float = 0.0
	var crumb_value: float = 0.0
	var made: Array[IceBlock] = []
	for piece: Dictionary in pieces:
		var litres: float = piece["litres"]
		if litres <= config.crumb_max_litres:
			crumbs += litres
			crumb_value += (piece["value"] as float) if piece.has("value") else litres * (piece.get("rate", 1.0) as float)
			continue
		var block: IceBlock = IceBlock.from_piece(_next_id, piece, _terrain.cell_size())
		_next_id += 1
		blocks[block.id] = block
		made.append(block)
	made.sort_custom(func(a: IceBlock, b: IceBlock) -> bool: return a.grid.origin.y < b.grid.origin.y)
	for block: IceBlock in made:
		_settle(block)
		block_added.emit(block)
	return {"crumbs": crumbs, "crumb_value": crumb_value}


## Every PC (from SawService._on_saw_applied): cuts grooves into block `id`
## and splits it into its pieces. Returns add_pieces()' numbers plus "cut"
## (litres in the grooves) and "rate" (value per litre).
func saw_block(id: int, slots: Array[SawSlot]) -> Dictionary:
	var block: IceBlock = get_block(id)
	if block == null:
		return {"crumbs": 0.0, "crumb_value": 0.0, "cut": 0.0, "rate": 1.0}
	var cut: float = 0.0
	for slot: SawSlot in slots:
		var box: AABB = slot.bounds()
		cut += block.grid.subtract_shape(box.get_center(), box.size.length() * 0.5 + block.grid.cell_size,
				slot.distance).litres
	var out: Dictionary = _split(block)
	out["cut"] = cut
	out["rate"] = block.value_per_litre
	return out


## Every PC, when a new pit is built: no blocks (a save may follow).
func reset_for_new_pit() -> void:
	for id: int in blocks.keys():
		block_removed.emit(id)
	blocks.clear()
	_next_id = 1


## Every PC: blocks over pit-space `area` drop if what held them is gone.
func settle_above(area: AABB) -> void:
	var over: Array[IceBlock] = []
	for block: IceBlock in blocks.values():
		var b: AABB = block.bounds()
		if b.position.x <= area.end.x and b.end.x >= area.position.x and b.position.z <= area.end.z \
				and b.end.z >= area.position.z and b.end.y >= area.position.y:
			over.append(block)
	over.sort_custom(func(a: IceBlock, b: IceBlock) -> bool: return a.grid.origin.y < b.grid.origin.y)
	for block: IceBlock in over:
		if _settle(block):
			block_moved.emit(block)


## Save / late-join data.
func get_snapshot() -> Dictionary:
	var list: Array[Dictionary] = []
	for block: IceBlock in blocks.values():
		list.append(block.to_dict())
	return {"blocks": list, "next_id": _next_id, "next_seed": _next_seed}


## Restores get_snapshot() data.
func load_snapshot(data: Dictionary) -> void:
	reset_for_new_pit()
	for entry: Dictionary in data.get("blocks", []):
		var block: IceBlock = IceBlock.from_dict(entry, _terrain.cell_size())
		if block != null:
			blocks[block.id] = block
			block_added.emit(block)
	_next_id = data.get("next_id", 1)
	_next_seed = data.get("next_seed", 1)


## Lines for the debug overlay's saw panel.
func debug_lines() -> PackedStringArray:
	var total: float = 0.0
	var heavy: int = 0
	for block: IceBlock in blocks.values():
		total += block.litres
		heavy += 0 if can_carry(block.litres) else 1
	return PackedStringArray(["blocks %d (%d too heavy), %.1f L in blocks, next id %d, carry max %.0f L" % [
		blocks.size(), heavy, total, _next_id, config.carry_max_litres]])


@rpc("any_peer", "call_remote", "reliable")
func _rpc_pick_up(id: int) -> void:
	if Net.is_host():
		_apply_pick_up(multiplayer.get_remote_sender_id(), id)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_chip(id: int, hit_world: Vector3, aim_world: Vector3, tool_id: StringName) -> void:
	if Net.is_host():
		_apply_chip(multiplayer.get_remote_sender_id(), id, hit_world, aim_world, tool_id)


## HOST ONLY. The only place a block goes into a pack.
func _apply_pick_up(peer_id: int, id: int) -> void:
	var block: IceBlock = get_block(id)
	if block == null:
		return
	if not can_carry(block.litres):
		Net.notify_peer(peer_id, "Too heavy to carry (%s). Saw it into pieces under %s." % [
			IceWeight.tag(block.litres), IceWeight.tag(config.carry_max_litres)])
		return
	var room: float = GameSession.inventory.get_capacity() - GameSession.inventory.get_litres(peer_id)
	if room < block.litres:
		Net.notify_peer(peer_id, "No room in your pack for this block. Sell your ice to the polar bear.")
		return
	GameSession.inventory.host_add_ice(peer_id, block.litres,
			block.litres * block.value_per_litre * config.block_value_multiplier)
	_on_removed_applied(id)
	_on_removed_applied_remote.rpc(id)


## HOST ONLY. A hauler bear takes block `id` off the floor to sell at the
## bear shop (Avery: blocks left on the floor "can be moved by a hauler").
## The only place a bear takes a block. Returns (litres, value), ZERO if the
## block is gone.
func host_take_by_bear(id: int) -> Vector2:
	assert(Net.is_host())
	var block: IceBlock = get_block(id)
	if block == null:
		return Vector2.ZERO
	var taken: Vector2 = Vector2(block.litres, block.litres * block.value_per_litre * config.block_value_multiplier)
	_on_removed_applied(id)
	_on_removed_applied_remote.rpc(id)
	return taken


## HOST ONLY. Validates a chip on a block and sends it to every PC.
func _apply_chip(peer_id: int, id: int, hit_world: Vector3, aim_world: Vector3, tool_id: StringName) -> void:
	var tool: ToolDefinition = ToolCatalog.get_tool(tool_id)
	if tool == null or get_block(id) == null or not GameSession.upgrades.owns_tool(tool_id):
		return
	var stats: Dictionary[StringName, float] = GameSession.upgrades.get_tool_stats(tool)
	var now: int = Time.get_ticks_msec()
	if now - _last_chip_msec.get(peer_id, -100000) < int(stats[StatIds.SWING_COOLDOWN] * 800.0):
		return
	if GameSession.inventory.is_full(peer_id):
		Net.notify_peer(peer_id, "Pack full! Sell your ice to the polar bear.")
		return
	_last_chip_msec[peer_id] = now
	var radius: float = maxf(stats[StatIds.BRUSH_RADIUS], _terrain.min_chip_radius())
	var aim: Vector3 = (_terrain.global_basis.inverse() * aim_world).normalized()
	var center: Vector3 = _terrain.to_local(hit_world) + aim * radius * tool.bite_depth_ratio
	var op: CarveOp = CarveOp.create(center, radius, stats[StatIds.ROUGHNESS], _next_seed)
	_next_seed += 1
	var rate: float = get_block(id).value_per_litre
	var out: Dictionary = _on_chip_applied(id, op.to_dict())
	_on_chip_applied_remote.rpc(id, op.to_dict())
	var litres: float = (out["cut"] as float) + (out["crumbs"] as float)
	if litres > 0.0:
		GameSession.inventory.host_add_ice(peer_id, litres, litres * rate)


@rpc("authority", "call_remote", "reliable")
func _on_chip_applied_remote(id: int, op_data: Dictionary) -> void:
	_on_chip_applied(id, op_data)


## Every PC: chip the block and split it if the chip broke it apart.
func _on_chip_applied(id: int, op_data: Dictionary) -> Dictionary:
	var block: IceBlock = get_block(id)
	if block == null:
		return {"cut": 0.0, "crumbs": 0.0, "crumb_value": 0.0}
	var op: CarveOp = CarveOp.from_dict(op_data)
	var cut: float = block.grid.carve(op).litres
	var out: Dictionary = _split(block)
	out["cut"] = cut
	return out


@rpc("authority", "call_remote", "reliable")
func _on_removed_applied_remote(id: int) -> void:
	_on_removed_applied(id)


## Every PC: block `id` was picked up.
func _on_removed_applied(id: int) -> void:
	var block: IceBlock = get_block(id)
	if block == null:
		return
	blocks.erase(id)
	block_removed.emit(id)
	settle_above(block.bounds())


# Replaces a changed block by its pieces (new ids; small ones are crumbs).
func _split(block: IceBlock) -> Dictionary:
	blocks.erase(block.id)
	block_removed.emit(block.id)
	var out: Dictionary = add_pieces(block.pieces())
	settle_above(block.bounds())
	return out


# Drops a block straight down onto the pit's ice or another block, whole
# grid cells at a time (so it stays on the pit's grid). Returns true if it moved.
func _settle(block: IceBlock) -> bool:
	var cell: float = block.grid.cell_size
	var g: IceBlockGrid = block.grid
	var bottoms: PackedVector3Array = PackedVector3Array()  # lowest ice point of each column
	for z: int in g.points.z:
		for x: int in g.points.x:
			for y: int in g.points.y:
				if g.values[g.index(x, y, z)] < 0.0:
					bottoms.append(g.point_position(x, y, z))
					break
	if bottoms.is_empty():
		return false
	var others: Array[IceBlock] = []
	var box: AABB = block.bounds()
	for other: IceBlock in blocks.values():
		var o: AABB = other.bounds()
		if other != block and o.position.y < box.end.y and o.position.x <= box.end.x and o.end.x >= box.position.x \
				and o.position.z <= box.end.z and o.end.z >= box.position.z:
			others.append(other)
	var drop: int = 0
	while drop < config.max_drop_cells:
		var down: Vector3 = Vector3.DOWN * cell * (drop + 1)
		var blocked: bool = false
		for p: Vector3 in bottoms:
			var q: Vector3 = p + down
			if q.y < 0.0 or _terrain.sample(q) < 0.0:
				blocked = true
				break
			for other: IceBlock in others:
				if other.solid_at(q):
					blocked = true
					break
			if blocked:
				break
		if blocked:
			break
		drop += 1
	if drop == 0:
		return false
	g.origin += Vector3.DOWN * cell * drop
	return true
