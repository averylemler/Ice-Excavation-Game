class_name EconomyService
extends Node
## The team wallet. The ONLY place money changes. Selling ice, paying for
## upgrades and the specimen bonus all come through here.
## Must NOT change ice, packs (except via InventoryService.host_*) or upgrades.

## Emitted on every peer whenever money changes.
signal money_changed(new_total: int, delta: int, reason: StringName)
## HOST ONLY: emitted after ice is sold (at the bear's stand or by the bucket
## lift). litres = ice sold; best_rate = value per litre of the most valuable
## ice in it (-1 if unknown). The polar bear's town counts these
## (VillageService).
signal ice_sold(dollars: int, litres: float, best_rate: float)

@export var config: EconomyConfig

var _wallet: WalletState = WalletState.new()


func _ready() -> void:
	assert(config != null, "EconomyService needs an EconomyConfig")
	_wallet.money = config.starting_money


## Dollars per litre right now: base price x upgrades (the pit's layer value
## is added where the ice is chipped).
func get_price_per_litre() -> float:
	var price: float = config.price_per_litre
	if GameSession.upgrades != null:
		price = GameSession.upgrades.get_stat(StatIds.SELL_PRICE, price)
	return price


## Current team money.
func get_money() -> int:
	return _wallet.money


## Asks to sell everything in the caller's pack. Anyone may call.
func request_sell() -> void:
	if Net.is_host():
		_apply_sell(Net.local_peer_id())
	else:
		_rpc_request_sell.rpc_id(Net.HOST_PEER_ID)


## HOST ONLY. Takes money if there is enough. Returns true on success.
func host_try_spend(amount: int, reason: StringName) -> bool:
	assert(Net.is_host())
	if amount < 0 or _wallet.money < amount:
		return false
	_change_money(-amount, reason)
	return true


## HOST ONLY. Pays for ice that left the pit some other way than a player's
## pack being sold at the bear's stand (the bucket lift). `litres` (if known)
## tells the bear which layer the ice came from; `layer_rate` (if > 0) says
## it directly, for ice blocks whose value includes their price multiplier.
## Returns dollars paid.
func host_sell_ice(value_litres: float, reason: StringName, litres: float = 0.0, layer_rate: float = -1.0) -> int:
	assert(Net.is_host())
	var dollars: int = int(WalletState.sell_value(value_litres, get_price_per_litre()).x)
	if dollars > 0:
		_change_money(dollars, reason)
		var rate: float = layer_rate if layer_rate > 0.0 else (value_litres / litres if litres > 0.0 else -1.0)
		ice_sold.emit(dollars, litres if litres > 0.0 else value_litres, rate)
	return dollars


## HOST ONLY. Adds money (specimen bonus, cheats).
func host_add_money(amount: int, reason: StringName) -> void:
	assert(Net.is_host())
	_change_money(amount, reason)


## Save / late-join data.
func get_snapshot() -> Dictionary:
	return {"money": _wallet.money}


## Restores get_snapshot() data.
func load_snapshot(data: Dictionary) -> void:
	var money: int = data.get("money", config.starting_money)
	_on_money_applied(money, money - _wallet.money, &"load")


## Lines for the debug overlay's economy panel.
func debug_lines() -> PackedStringArray:
	var lines: PackedStringArray = PackedStringArray(["money $%d  price $%.2f/L" % [_wallet.money, get_price_per_litre()]])
	for i: int in range(maxi(0, _wallet.history.size() - 4), _wallet.history.size()):
		var entry: Dictionary = _wallet.history[i]
		lines.append("  %+d (%s) -> %d" % [entry["delta"], entry["reason"], entry["total"]])
	return lines


## Client -> host.
@rpc("any_peer", "call_remote", "reliable")
func _rpc_request_sell() -> void:
	if Net.is_host():
		_apply_sell(multiplayer.get_remote_sender_id())


## HOST ONLY. The only place ice is turned into money.
func _apply_sell(peer_id: int) -> void:
	var litres: float = GameSession.inventory.get_litres(peer_id)
	var value: float = GameSession.inventory.get_value(peer_id)
	var best_rate: float = GameSession.inventory.get_best_rate(peer_id)
	var sale: Vector2 = WalletState.sell_value(value, get_price_per_litre())
	var dollars: int = int(sale.x)
	if dollars <= 0:
		Net.notify_peer(peer_id, "Nothing to sell. Chip some ice first!")
		return
	# Deeper pit ice is worth more per litre, so value and litres can differ.
	var sold_litres: float = litres * sale.y / value if value > 0.0 else 0.0
	GameSession.inventory.host_remove_ice(peer_id, sold_litres)
	_change_money(dollars, &"sell")
	ice_sold.emit(dollars, sold_litres, best_rate)
	Net.notify_peer(peer_id, "The polar bear bought %s of ice for $%d" % [IceWeight.tag(sold_litres), dollars])
	Log.info(&"economy", "Peer %d sold %.2f L for $%d" % [peer_id, sold_litres, dollars])


func _change_money(delta: int, reason: StringName) -> void:
	var total: int = _wallet.money + delta
	_on_money_applied(total, delta, reason)
	_on_money_applied_remote.rpc(total, delta, reason)


## Host -> other peers.
@rpc("authority", "call_remote", "reliable")
func _on_money_applied_remote(total: int, delta: int, reason: StringName) -> void:
	_on_money_applied(total, delta, reason)


## Every peer: store and announce the new total.
func _on_money_applied(total: int, delta: int, reason: StringName) -> void:
	_wallet.change(total - _wallet.money, reason)
	money_changed.emit(total, delta, reason)
