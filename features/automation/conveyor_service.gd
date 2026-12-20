class_name ConveyorService
extends ConveyorBelts
## Host authority for the conveyor line beside the pit: belts the team lays
## anywhere on the snow outside the rim, the camp deck or the boardwalk (free
## placement, Avery), and the Block Compactor. Belts whose ends meet make a
## line (AutomationLine.trace_all). From the Hopper it runs to the compactor,
## or straight to the bear shop, which buys the ice that arrives. The
## compactor presses blocks worth block_value_multiplier times as much and
## keeps them (Avery: machines don't sell on their own) until a belt from the
## compactor carries them to the shop, a hauler bear fetches them
## (host_take_blocks) or a player takes them (E: into your pack). A full
## compactor stops the hopper's line.
## request_* -> _apply_* (host) -> _on_*_applied (every PC). World space.
## Saved as section "conveyor", reset by a new pit.
## Must NOT change money except through EconomyService.host_sell_ice.

## Every PC: the compactor's fill changed.
signal compactor_filled(litres: float)
## Every PC: a load of `amount` litres starts riding the line for `seconds`.
signal load_released(amount: float, seconds: float)
## Every PC: the compactor pressed a block worth `dollars` (it rides to the
## shop if a belt runs there, else it waits in the compactor).
signal block_pressed(dollars: int)
## Every PC: the compactor's stock of blocks changed.
signal stock_changed(litres: float)


var compactor_litres: float = 0.0
## Pressed blocks waiting in the compactor (litres). Every PC.
var stock_litres: float = 0.0
## Added to block_value_multiplier (bears running the line; set by WorkerService).
var extra_multiplier: float = 0.0
## Host: dollars the blocks sold for this session (debug).
var block_dollars: int = 0
var blocks_pressed: int = 0

# Host only.
var _compactor_value: float = 0.0
var _riding: Array[Dictionary] = []  # {"t", "litres", "value", "block": bool}
var _stock_value: float = 0.0


## HOST ONLY: true if the hopper's line can take another load (it runs to
## the shop, or the compactor has room for more blocks).
func host_line_room() -> bool:
	var to_store: bool = line["to_store"]
	return to_store or block_line["connected"] or stock_litres < config.compactor_stock_litres


## Litres of pressed blocks waiting for a hauler bear or a player.
func blocks_litres() -> float:
	return stock_litres


## HOST ONLY: a hauler bear takes up to `amount` litres of blocks.
## Returns (litres, value with the blocks' price multiplier).
func host_take_blocks(amount: float) -> Vector2:
	assert(Net.is_host())
	return _apply_take_blocks(amount)


## Asks to take the compactor's blocks into the caller's pack (E on it).
func request_take_blocks() -> void:
	if Net.is_host():
		_apply_take_blocks_into_pack(Net.local_peer_id())
	else:
		_rpc_take_blocks.rpc_id(Net.HOST_PEER_ID)


## HOST ONLY: a load of ice from the hopper starts riding the line. Called
## from HopperService._apply_release.
func host_ride(amount: float, value: float) -> void:
	assert(Net.is_host())
	var length: float = line["length"]
	var seconds: float = length / maxf(config.belt_speed, 0.1)
	_riding.append({"t": seconds, "litres": amount, "value": value})
	load_released.emit(amount, seconds)
	_on_load_remote.rpc(amount, seconds)


func _process(delta: float) -> void:
	if not Net.is_host():
		return
	for i: int in range(_riding.size() - 1, -1, -1):
		_riding[i]["t"] -= delta
		if _riding[i]["t"] <= 0.0:
			var entry: Dictionary = _riding.pop_at(i)
			var amount: float = entry["litres"]
			var value: float = entry["value"]
			var to_store: bool = line["to_store"]
			var block: bool = entry.get("block", false)
			if block or to_store:
				_apply_store_sale(amount, value, block)
			else:
				_apply_press(amount, value)


## Every PC, when a new pit is built: no belts, no compactor, nothing riding.
func reset_for_new_pit() -> void:
	_riding.clear()
	load_snapshot({})


## Save / late-join data (loads riding the belts are not kept).
func get_snapshot() -> Dictionary:
	return {"belts": belts.duplicate(true), "compactor": compactor_placed, "pos": compactor_pos,
		"yaw": compactor_yaw, "litres": compactor_litres, "value": _compactor_value,
		"stock": stock_litres, "stock_value": _stock_value}


## Restores get_snapshot() data.
func load_snapshot(data: Dictionary) -> void:
	_compactor_value = data.get("value", 0.0)
	var list: Array = data.get("belts", [])
	var placed: bool = data.get("compactor", false)
	var at: Vector3 = data.get("pos", Vector3.ZERO)
	var facing: float = data.get("yaw", 0.0)
	var fill: float = data.get("litres", 0.0)
	_on_line_applied(list, placed, at, facing)
	_on_fill_applied(fill)
	_stock_value = data.get("stock_value", 0.0)
	var stock: float = data.get("stock", 0.0)
	_on_stock_applied(stock)


## Lines for the debug overlay's "Conveyor line" panel.
func debug_lines() -> PackedStringArray:
	return PackedStringArray([
		"line %s: %d / %d belts, %d in the line, %s, %.1f m" % ["owned" if has_line() else "not bought",
			belts.size(), config.max_belts, (line["belts"] as Array).size(),
			"CONNECTED" if line["connected"] else "not connected", line["length"]],
		"compactor %s: %.0f / %.0f L, %d loads riding, line to %s" % ["placed" if compactor_placed else "not placed",
			compactor_litres, config.block_litres, _riding.size(), "the SHOP" if line["to_store"] else "the compactor"],
		"blocks %d pressed ($%d), %.0f / %.0f L waiting, belt to the shop: %s" % [blocks_pressed, block_dollars,
			stock_litres, config.compactor_stock_litres, "yes" if blocks_ride_to_store() else "no"],
	])


@rpc("any_peer", "call_remote", "reliable")
func _rpc_take_blocks() -> void:
	if Net.is_host():
		_apply_take_blocks_into_pack(multiplayer.get_remote_sender_id())


## HOST ONLY. A load reached the compactor; full blocks are pressed and
## kept, or put on the belt to the shop.
func _apply_press(amount: float, value: float) -> void:
	var fill: float = compactor_litres + amount
	_compactor_value += value
	var stock: float = stock_litres
	while fill >= config.block_litres:
		var share: float = _compactor_value * config.block_litres / fill
		_compactor_value -= share
		fill -= config.block_litres
		var worth: float = share * (_block_multiplier() + extra_multiplier)
		var dollars: int = int(WalletState.sell_value(worth, GameSession.economy.get_price_per_litre()).x)
		blocks_pressed += 1
		block_dollars += dollars
		if blocks_ride_to_store():
			var length: float = block_line["length"]
			_riding.append({"t": length / maxf(config.belt_speed, 0.1), "litres": config.block_litres, "value": worth, "block": true})
		else:
			stock += config.block_litres
			_stock_value += worth
		block_pressed.emit(dollars)
		_on_block_remote.rpc(dollars)
	_on_fill_applied(fill)
	_on_fill_applied_remote.rpc(fill)
	if stock != stock_litres:
		_set_stock(stock)


## HOST ONLY. Ice (or a block) rode a belt to the bear shop, which buys it.
func _apply_store_sale(amount: float, value: float, block: bool) -> void:
	GameSession.economy.host_sell_ice(value, &"ice_block" if block else &"belt_store", amount,
		block_layer_rate(amount, value) if block else -1.0)


## The ice layer's value per litre in blocks of `litres` worth `value`
## (their price multiplier taken out), so Bearville sees the ice it was.
func block_layer_rate(litres: float, value: float) -> float:
	return value / litres / maxf(config.block_value_multiplier + extra_multiplier, 0.01) if litres > 0.0 else -1.0


## HOST ONLY. The only place blocks leave the compactor's stock.
func _apply_take_blocks(amount: float) -> Vector2:
	if stock_litres <= 0.01:
		return Vector2.ZERO
	var take: float = minf(stock_litres, amount)
	var value: float = _stock_value * take / stock_litres
	_stock_value -= value
	_set_stock(stock_litres - take)
	return Vector2(take, value)


## HOST ONLY. Blocks go into `peer_id`'s pack, as much as fits.
func _apply_take_blocks_into_pack(peer_id: int) -> void:
	var inventory: InventoryService = GameSession.inventory
	var room: float = inventory.get_capacity() - inventory.get_litres(peer_id)
	if stock_litres <= 0.01:
		Net.notify_peer(peer_id, "No blocks waiting in the compactor yet.")
		return
	if room <= 0.01:
		Net.notify_peer(peer_id, "Your pack is full. Sell it to the polar bear first.")
		return
	var taken: Vector2 = _apply_take_blocks(room)
	inventory.host_add_ice(peer_id, taken.x, taken.y, block_layer_rate(taken.x, taken.y))


func _set_stock(stock: float) -> void:
	_on_stock_applied(stock)
	_on_stock_applied_remote.rpc(stock)


@rpc("authority", "call_remote", "reliable")
func _on_stock_applied_remote(stock: float) -> void:
	_on_stock_applied(stock)


## Every PC.
func _on_stock_applied(stock: float) -> void:
	stock_litres = maxf(stock, 0.0)
	stock_changed.emit(stock_litres)


@rpc("authority", "call_remote", "reliable")
func _on_fill_applied_remote(fill: float) -> void:
	_on_fill_applied(fill)


@rpc("authority", "call_remote", "reliable")
func _on_load_remote(amount: float, seconds: float) -> void:
	load_released.emit(amount, seconds)


@rpc("authority", "call_remote", "reliable")
func _on_block_remote(dollars: int) -> void:
	block_pressed.emit(dollars)


## Every PC.
func _on_fill_applied(fill: float) -> void:
	compactor_litres = fill
	compactor_filled.emit(fill)


# The compactor's price multiplier with Production upgrades (StatIds.BLOCK_PRICE).
func _block_multiplier() -> float:
	if GameSession.upgrades == null:
		return config.block_value_multiplier
	return GameSession.upgrades.get_stat(StatIds.BLOCK_PRICE, config.block_value_multiplier)
