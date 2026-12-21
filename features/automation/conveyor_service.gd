class_name ConveyorService
extends ConveyorBelts
## Host authority for the ice on the conveyor lines (the layout is in
## ConveyorBelts). Loads ride each line for length / belt_speed seconds and
## then reach its sink: a Block Compactor presses them into blocks worth
## block_value_multiplier times as much (1.5x, raised by Production
## upgrades); a Trading Chute or the bear shop buys what arrives. A
## compactor sends its blocks down its own line if it has one, else keeps
## them (Avery: machines don't sell on their own) until a hauler bear
## (host_take_blocks) or a player (E: into your pack) takes them. A full
## compactor stops the hopper lines that feed it.
## request_* -> _apply_* (host) -> _on_*_applied (every PC). World space.
## Saved as section "conveyor", reset by a new pit.
## Must NOT change money except through EconomyService.host_sell_ice.

## Every PC: compactor `id`'s fill or stock of blocks changed.
signal compactor_changed(id: int)
## Every PC: a load of `amount` litres (a block if `block`) starts riding
## the line from `source` for `seconds`.
signal load_released(source: String, amount: float, seconds: float, block: bool)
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
var _riding: Array[Dictionary] = []  # {"t", "litres", "value", "block", "source", "sink"}
var _fill_value: Dictionary[int, float] = {}
var _stock_value: Dictionary[int, float] = {}


## HOST ONLY: true if `line` (from a hopper) can take another load: it runs
## to a chute or the shop, or to a compactor with room for more blocks.
func host_line_room(line: Dictionary) -> bool:
	var sink: String = line.get("sink", "")
	if not sink.begins_with("c:"):
		return sink != ""
	var at: int = compactor_index(int(sink.substr(2)))
	if at < 0:
		return false
	var stock: float = compactors[at]["stock"]
	var id: int = compactors[at]["id"]
	return blocks_ride(id) or stock < config.compactor_stock_litres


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


## HOST ONLY: a load of ice from a hopper starts riding `line`. Called from
## HopperService._apply_release.
func host_ride(line: Dictionary, amount: float, value: float) -> void:
	assert(Net.is_host())
	_start_ride(line, amount, value, false)


func _process(delta: float) -> void:
	if not Net.is_host():
		return
	for i: int in range(_riding.size() - 1, -1, -1):
		_riding[i]["t"] -= delta
		if _riding[i]["t"] <= 0.0:
			var entry: Dictionary = _riding.pop_at(i)
			_apply_arrive(entry)


## Every PC, when a new pit is built: no belts, no machines, nothing riding.
func reset_for_new_pit() -> void:
	_riding.clear()
	load_snapshot({})


## Save / late-join data (loads riding the belts are not kept).
func get_snapshot() -> Dictionary:
	return {"belts": belts.duplicate(true), "compactors": compactors.duplicate(true), "chutes": chutes.duplicate(true),
		"next_id": _next_id, "fill_value": _fill_value.duplicate(), "stock_value": _stock_value.duplicate()}


## Restores get_snapshot() data (and older saves with one compactor).
func load_snapshot(data: Dictionary) -> void:
	data = AutomationSaves.conveyor(data)
	var fills: Dictionary = data.get("fill_value", {})
	var stocks: Dictionary = data.get("stock_value", {})
	_fill_value.assign(fills)
	_stock_value.assign(stocks)
	var belt_list: Array = data.get("belts", [])
	var compactor_list: Array = data.get("compactors", [])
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
func _start_ride(line: Dictionary, amount: float, value: float, block: bool) -> void:
	var length: float = line["length"]
	var seconds: float = length / maxf(config.belt_speed, 0.1)
	_riding.append({"t": seconds, "litres": amount, "value": value, "block": block,
		"source": line["source"], "sink": line["sink"]})
	load_released.emit(line["source"], amount, seconds, block)
	_on_load_remote.rpc(line["source"], amount, seconds, block)


## HOST ONLY. A load reached the end of its line.
func _apply_arrive(entry: Dictionary) -> void:
	var sink: String = entry["sink"]
	var amount: float = entry["litres"]
	var value: float = entry["value"]
	var block: bool = entry["block"]
	if sink.begins_with("c:") and not block and compactor_index(int(sink.substr(2))) >= 0:
		_apply_press(compactor_index(int(sink.substr(2))), amount, value)
	elif sink == "shop" or (sink.begins_with("t:") and machine_pos(sink) != Vector3.INF):
		_apply_sale(sink, amount, value, block)
	else:
		_apply_sale("shop", amount, value, block)  # its machine was taken away mid-ride: the bear shop buys it


## HOST ONLY. A load reached compactor number `index`; full blocks are
## pressed and kept, or sent down the compactor's own line.
func _apply_press(index: int, amount: float, value: float) -> void:
	var c: Dictionary = compactors[index].duplicate()
	var id: int = c["id"]
	var fill: float = (c["litres"] as float) + amount
	var fill_value: float = _fill_value.get(id, 0.0) + value
	var stock: float = c["stock"]
	while fill >= config.block_litres:
		var share: float = fill_value * config.block_litres / fill
		fill_value -= share
		fill -= config.block_litres
		var worth: float = share * (_block_multiplier() + extra_multiplier)
		var dollars: int = int(WalletState.sell_value(worth, GameSession.economy.get_price_per_litre()).x)
		blocks_pressed += 1
		block_dollars += dollars
		var out: Dictionary = line_from("c:%d" % id)
		if out["connected"]:
			_start_ride(out, config.block_litres, worth, true)
		else:
			stock += config.block_litres
			_stock_value[id] = _stock_value.get(id, 0.0) + worth
		block_pressed.emit(id, dollars)
		_on_block_remote.rpc(id, dollars)
	_fill_value[id] = fill_value
	_set_compactor(id, fill, stock)


## HOST ONLY. Ice (or a block) reached a Trading Chute or the bear shop, which buys it.
func _apply_sale(sink: String, amount: float, value: float, block: bool) -> void:
	var reason: StringName = &"trading_chute" if sink.begins_with("t:") else (&"ice_block" if block else &"belt_store")
	var dollars: int = GameSession.economy.host_sell_ice(value, reason, amount,
		block_layer_rate(amount, value) if block else -1.0)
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
	var stock: float = compactors[index]["stock"]
	if stock <= 0.01:
		return Vector2.ZERO
	var take: float = minf(stock, amount)
	var value: float = _stock_value.get(id, 0.0) * take / stock
	_stock_value[id] = _stock_value.get(id, 0.0) - value
	var fill: float = compactors[index]["litres"]
	_set_compactor(id, fill, stock - take)
	return Vector2(take, value)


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
func _on_load_remote(source: String, amount: float, seconds: float, block: bool) -> void:
	load_released.emit(source, amount, seconds, block)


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
	return GameSession.upgrades.get_stat(StatIds.BLOCK_PRICE, config.block_value_multiplier)
