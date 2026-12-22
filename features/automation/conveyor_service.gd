class_name ConveyorService
extends ConveyorBelts
## Host authority for the ice on the conveyor lines (the layout is in
## ConveyorBelts). Loads ride each line for length / belt_speed seconds and
## then reach its sink: a Block Compactor presses them into blocks worth
## block_value_multiplier times as much (1.5x, raised by Production
## upgrades); a Trading Chute or the bear shop buys what arrives; a Belt
## Splitter, Sorter, Storage Silo or Ice Polisher (LineMachineService) takes
## it in and sends it on. A compactor sends its blocks down its own line if it
## has one with room, else keeps
## them (Avery: machines don't sell on their own) until a hauler bear
## (host_take_blocks) or a player (E: into your pack) takes them. A full
## compactor stops the hopper lines that feed it.
## request_* -> _apply_* (host) -> _on_*_applied (every PC). World space.
## Saved as section "conveyor", reset by a new pit.
## Must NOT change money except through EconomyService.host_sell_ice.

## Every PC: compactor `id`'s fill or stock of blocks changed.
signal compactor_changed(id: int)
## Every PC: a load of `amount` litres starts riding
## the line from `source` for `seconds`. `form` is its IceLoad.Form.
signal load_released(source: String, amount: float, seconds: float, form: int)
## Every PC: compactor `id` pressed a block worth `dollars`.
signal block_pressed(id: int, dollars: int)
## Every PC: machine `sink` ("t:<id>" or "shop") sold what a belt brought for `dollars`.
signal sold_at(sink: String, dollars: int)

## Added to the block price multiplier (bears running the line; set by WorkerService).
var extra_multiplier: float = 0.0
## Host: dollars the blocks were worth when pressed this session (debug).
var block_dollars: int = 0
var blocks_pressed: int = 0
## Host: dollars Trading Chutes paid this session (debug).
var chute_dollars: int = 0

# Host only.
var _riding: Array[Dictionary] = []  # {"t", "load" (IceLoad), "source", "sink"}
var _press: BlockPress = BlockPress.new()
var _block_wait: Dictionary[int, float] = {}  # compactor id -> seconds until its next block may ride


## HOST ONLY: true if a load of `form` (IceLoad.Form) may set out on `line`
## now: the machine at its end takes that form, has room and may work.
func host_line_room(line: Dictionary, form: int = IceLoad.Form.LOOSE) -> bool:
	var sink: String = line.get("sink", "")
	if sink == "" or not AutomationWork.works(machine_pos(sink)):
		return false  # nothing there, or dark at night with no lamp nearby
	if sink.begins_with("c:"):
		var at: int = compactor_index(int(sink.substr(2)))
		return at >= 0 and form == IceLoad.Form.LOOSE and (compactors[at]["stock"] as float) < config.compactor_stock_litres
	if LineMachineList.is_key(sink):
		return _line_machines.host_accepts(sink, form, _riding_to(sink))
	return true


## Litres of pressed blocks waiting in compactor number `index` (in `compactors`).
func blocks_litres(index: int = 0) -> float:
	return compactors[index]["stock"] if index >= 0 and index < compactors.size() else 0.0


## HOST ONLY: a hauler bear takes up to `amount` litres of blocks from
## compactor number `index`. Returns (litres, value with the blocks' price).
func host_take_blocks(amount: float, index: int = 0) -> Vector2:
	assert(Net.is_host())
	return _apply_take_blocks(index, amount)


## Asks to take compactor `id`'s blocks into the caller's pack (E on it).
func request_take_blocks(id: int) -> void:
	if Net.is_host():
		_apply_take_blocks_into_pack(Net.local_peer_id(), id)
	else:
		_rpc_take_blocks.rpc_id(Net.HOST_PEER_ID, id)


## HOST ONLY: `batch` (an IceLoad) starts riding `line`. Called by the
## machine that sends it (HopperService, LineMachineService).
func host_ride(line: Dictionary, batch: Dictionary) -> void:
	assert(Net.is_host())
	_start_ride(line, batch)


func _process(delta: float) -> void:
	if not Net.is_host():
		return
	for i: int in range(_riding.size() - 1, -1, -1):
		_riding[i]["t"] -= delta
		if _riding[i]["t"] <= 0.0:
			var entry: Dictionary = _riding.pop_at(i)
			_apply_arrive(entry)
	for c: Dictionary in compactors:
		_tick_blocks(c["id"] as int, c["stock"] as float, delta)


# Host: litres already on their way to machine `sink`.
func _riding_to(sink: String) -> float:
	var total: float = 0.0
	for entry: Dictionary in _riding:
		if entry["sink"] == sink:
			total += (entry["load"] as Dictionary)["litres"]
	return total


# Host: compactor `id` puts its next waiting block on its line, if it has one with room.
func _tick_blocks(id: int, waiting: float, delta: float) -> void:
	_block_wait[id] = _block_wait.get(id, 0.0) - delta
	if waiting <= 0.01 or _block_wait[id] > 0.0:
		return
	var line: Dictionary = line_from("c:%d" % id)
	if not line["connected"] or not host_line_room(line, IceLoad.Form.BLOCK):
		return
	_block_wait[id] = config.release_seconds
	_apply_release_block(id, line)


## Every PC, when a new pit is built: no belts, no machines, nothing riding.
func reset_for_new_pit() -> void:
	_riding.clear()
	load_snapshot({})


## Save / late-join data (loads riding the belts are not kept).
func get_snapshot() -> Dictionary:
	return {"belts": belts.duplicate(true), "compactors": compactors.duplicate(true), "chutes": chutes.duplicate(true),
		"next_id": _next_id, "press": _press.to_dict()}


## Restores get_snapshot() data (and older saves with one compactor).
func load_snapshot(data: Dictionary) -> void:
	data = AutomationSaves.conveyor(data)
	var belt_list: Array = data.get("belts", [])
	var compactor_list: Array = data.get("compactors", [])
	if data.has("press"):
		_press.from_dict(data["press"] as Dictionary)
	else:  # saved before blocks knew their layer
		_press.from_older_save(compactor_list, data.get("fill_value", {}) as Dictionary,
			data.get("stock_value", {}) as Dictionary, _block_multiplier())
	var chute_list: Array = data.get("chutes", [])
	var next_id: int = data.get("next_id", 1)
	_on_layout_applied(belt_list, compactor_list, chute_list, next_id)
	for c: Dictionary in compactors:
		compactor_changed.emit(c["id"])


## Lines for the debug overlay's "Conveyor line" panel.
func debug_lines() -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray([
		"belts %s: %d / %d, %d compactors, %d chutes, %d loads riding" % ["owned" if has_line() else "not bought",
			belts.size(), config.max_belts, compactors.size(), chutes.size(), _riding.size()],
		"blocks %d pressed ($%d), chutes paid $%d, price x%.2f" % [blocks_pressed, block_dollars, chute_dollars,
			_block_multiplier() + extra_multiplier]])
	for line: Dictionary in lines:
		out.append("  %s -> %s: %d belts, %.1f m" % [line["source"], line["sink"] if line["connected"] else "(not connected)",
			(line["belts"] as Array).size(), line["length"]])
	for c: Dictionary in compactors:
		out.append("  compactor %d: %.0f / %.0f L, blocks %.0f L waiting" % [c["id"], c["litres"], config.block_litres, c["stock"]])
	return out


@rpc("any_peer", "call_remote", "reliable")
func _rpc_take_blocks(id: int) -> void:
	if Net.is_host():
		_apply_take_blocks_into_pack(multiplayer.get_remote_sender_id(), id)


## HOST ONLY. Puts a load on `line` and tells every PC to show it riding.
func _start_ride(line: Dictionary, batch: Dictionary) -> void:
	var length: float = line["length"]
	var seconds: float = length / maxf(config.belt_speed, 0.1)
	var amount: float = batch["litres"]
	var form: int = batch["form"]
	_riding.append({"t": seconds, "load": batch, "source": line["source"], "sink": line["sink"]})
	load_released.emit(line["source"], amount, seconds, form)
	_on_load_remote.rpc(line["source"], amount, seconds, form)


## HOST ONLY. The next waiting block of compactor `id` rides off on `line`.
func _apply_release_block(id: int, line: Dictionary) -> void:
	var stock: IceStore = _press.stock(id)
	if stock.batches.is_empty():
		return
	var block: Dictionary = stock.take_from(0, config.block_litres)
	_set_compactor(id, _press.fill_litres(id), stock.litres())
	_start_ride(line, block)


## HOST ONLY. A load reached the end of its line. If its machine was taken
## away mid-ride, the bear shop buys it.
func _apply_arrive(entry: Dictionary) -> void:
	var sink: String = entry["sink"]
	var batch: Dictionary = entry["load"]
	if sink.begins_with("c:") and batch["form"] == IceLoad.Form.LOOSE and compactor_index(int(sink.substr(2))) >= 0:
		_apply_press(compactor_index(int(sink.substr(2))), batch)
	elif LineMachineList.is_key(sink) and _line_machines.host_arrive(sink, batch):
		return
	else:
		_apply_sale(sink if sink.begins_with("t:") and machine_pos(sink) != Vector3.INF else "shop", batch)


## HOST ONLY. A load reached compactor number `index`; full blocks are
## pressed and wait to ride on or be fetched.
func _apply_press(index: int, batch: Dictionary) -> void:
	var id: int = compactors[index]["id"]
	var made: PackedFloat32Array = _press.press(id, batch, config.block_litres, _block_multiplier() + extra_multiplier)
	for worth: float in made:
		var dollars: int = int(WalletState.sell_value(worth, GameSession.economy.get_price_per_litre()).x)
		blocks_pressed += 1
		block_dollars += dollars
		block_pressed.emit(id, dollars)
		_on_block_remote.rpc(id, dollars)
	_set_compactor(id, _press.fill_litres(id), _press.stock(id).litres())


## HOST ONLY. Ice (or a block) reached a Trading Chute or the bear shop, which buys it.
func _apply_sale(sink: String, batch: Dictionary) -> void:
	var block: bool = batch["form"] != IceLoad.Form.LOOSE
	var reason: StringName = &"trading_chute" if sink.begins_with("t:") else (&"ice_block" if block else &"belt_store")
	var dollars: int = GameSession.economy.host_sell_ice(batch["value"] as float, reason, batch["litres"] as float,
		IceLoad.rate(batch))
	if sink.begins_with("t:"):
		chute_dollars += dollars
	sold_at.emit(sink, dollars)
	_on_sold_remote.rpc(sink, dollars)


## The ice layer's value per litre in blocks of `litres` worth `value`
## (their price multiplier taken out), so Bearville sees the ice it was.
func block_layer_rate(litres: float, value: float) -> float:
	return value / litres / maxf(_block_multiplier() + extra_multiplier, 0.01) if litres > 0.0 else -1.0


## HOST ONLY. The only place blocks leave a compactor's stock by hand or bear.
func _apply_take_blocks(index: int, amount: float) -> Vector2:
	if index < 0 or index >= compactors.size():
		return Vector2.ZERO
	var id: int = compactors[index]["id"]
	var taken: Dictionary = _press.stock(id).take(amount)
	_set_compactor(id, _press.fill_litres(id), _press.stock(id).litres())
	return Vector2(taken["litres"] as float, taken["value"] as float)


## HOST ONLY. Compactor `id`'s blocks go into `peer_id`'s pack, as much as fits.
func _apply_take_blocks_into_pack(peer_id: int, id: int) -> void:
	var index: int = compactor_index(id)
	var inventory: InventoryService = GameSession.inventory
	var room: float = inventory.get_capacity() - inventory.get_litres(peer_id)
	if blocks_litres(index) <= 0.01:
		Net.notify_peer(peer_id, "No blocks waiting in the compactor yet.")
		return
	if room <= 0.01:
		Net.notify_peer(peer_id, "Your pack is full. Sell it to the polar bear first.")
		return
	var taken: Vector2 = _apply_take_blocks(index, room)
	inventory.host_add_ice(peer_id, taken.x, taken.y, block_layer_rate(taken.x, taken.y))


func _set_compactor(id: int, fill: float, stock: float) -> void:
	_on_compactor_applied(id, fill, stock)
	_on_compactor_applied_remote.rpc(id, fill, stock)


@rpc("authority", "call_remote", "reliable")
func _on_compactor_applied_remote(id: int, fill: float, stock: float) -> void:
	_on_compactor_applied(id, fill, stock)


## Every PC.
func _on_compactor_applied(id: int, fill: float, stock: float) -> void:
	var at: int = compactor_index(id)
	if at < 0:
		return
	compactors[at]["litres"] = maxf(fill, 0.0)
	compactors[at]["stock"] = maxf(stock, 0.0)
	compactor_changed.emit(id)


@rpc("authority", "call_remote", "reliable")
func _on_load_remote(source: String, amount: float, seconds: float, form: int) -> void:
	load_released.emit(source, amount, seconds, form)


@rpc("authority", "call_remote", "reliable")
func _on_block_remote(id: int, dollars: int) -> void:
	block_pressed.emit(id, dollars)


@rpc("authority", "call_remote", "reliable")
func _on_sold_remote(sink: String, dollars: int) -> void:
	sold_at.emit(sink, dollars)


# The compactor's price multiplier with Production upgrades (StatIds.BLOCK_PRICE).
func _block_multiplier() -> float:
	if GameSession.upgrades == null:
		return config.block_value_multiplier
	return GameSession.stat(StatIds.BLOCK_PRICE, config.block_value_multiplier)
