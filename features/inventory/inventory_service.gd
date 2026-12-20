class_name InventoryService
extends Node
## The pack: how many litres of chipped ice each player is carrying, and what
## that ice is worth ("value litres": deeper pit ice counts for more).
## Host-owned. Ice goes in when a carve lands (IceService) and comes out when
## sold (EconomyService). Must NOT change money or ice.

signal pack_changed(peer_id: int, litres: float, capacity: float)
signal pack_full(peer_id: int)
## A tool hit ice while this player's pack was full, so nothing was collected.
## Fires on every PC (the HUD flashes the warning for the local player).
signal pack_full_warning(peer_id: int)

@export var config: InventoryConfig

var _litres: Dictionary[int, float] = {}
var _value: Dictionary[int, float] = {}
## Litres not yet pressed by the ice compactor (pit machine).
var _loose: Dictionary[int, float] = {}
## HOST: value per litre of the most valuable chip in each pack since it was
## last empty (tells the polar bear which layer's ice it is buying).
var _best_rate: Dictionary[int, float] = {}


func _ready() -> void:
	assert(config != null, "InventoryService needs an InventoryConfig")


## Litres the player is carrying.
func get_litres(peer_id: int) -> float:
	return _litres.get(peer_id, 0.0)


## Value litres the player is carrying (what selling pays for).
func get_value(peer_id: int) -> float:
	return _value.get(peer_id, get_litres(peer_id))


## HOST: value per litre of the most valuable ice in the pack (1 = top
## layer), or -1 if the pack is empty or the ice came from a save.
func get_best_rate(peer_id: int) -> float:
	return _best_rate.get(peer_id, -1.0)


## Pack capacity in litres (base + upgrades).
func get_capacity() -> float:
	if GameSession.upgrades == null:
		return config.base_pack_capacity
	return GameSession.upgrades.get_stat(StatIds.PACK_CAPACITY, config.base_pack_capacity)


## True if the player cannot carry more ice.
func is_full(peer_id: int) -> bool:
	return get_litres(peer_id) >= get_capacity() - 0.001


## HOST ONLY (called from IceService._apply_carve). Adds ice, capped at
## capacity. value_litres < 0 means "same as litres". `layer_rate` (if > 0)
## is the ice layer's value per litre when value_litres includes a bonus
## (ice blocks), so the bear still sees which layer it came from.
func host_add_ice(peer_id: int, litres: float, value_litres: float = -1.0, layer_rate: float = -1.0) -> void:
	assert(Net.is_host())
	var before: float = get_litres(peer_id)
	var added: float = minf(before + litres, get_capacity()) - before
	var value: float = litres if value_litres < 0.0 else value_litres
	if litres > 0.0:
		_best_rate[peer_id] = maxf(get_best_rate(peer_id), layer_rate if layer_rate > 0.0 else value / litres)
		value *= maxf(added, 0.0) / litres  # only what fitted
	_loose[peer_id] = _loose.get(peer_id, before) + maxf(added, 0.0)
	_set_pack(peer_id, before + maxf(added, 0.0), get_value(peer_id) + value)
	if is_full(peer_id) and before < get_capacity() - 0.001:
		pack_full.emit(peer_id)
		host_warn_full(peer_id)


## HOST ONLY (IceService._apply_carve). Tells every PC that this player's
## tool hit ice their full pack could not take, so their HUD flashes the
## pack full warning. Changes no pack.
func host_warn_full(peer_id: int) -> void:
	assert(Net.is_host())
	_on_full_warning_applied(peer_id)
	_on_full_warning_applied_remote.rpc(peer_id)


## HOST ONLY (EconomyService._apply_sell, the bucket lift). Removes ice and
## its share of the value.
func host_remove_ice(peer_id: int, litres: float) -> void:
	assert(Net.is_host())
	var have: float = get_litres(peer_id)
	var left: float = maxf(have - litres, 0.0)
	var value_left: float = get_value(peer_id) * (left / have) if have > 0.0 else 0.0
	_loose[peer_id] = _loose.get(peer_id, have) * (left / have) if have > 0.0 else 0.0
	if left <= 0.001:
		_best_rate.erase(peer_id)
	_set_pack(peer_id, left, value_left)


## HOST ONLY (the ice compactor). Presses the loose ice in the pack to
## 1/ratio of its space; what it is worth stays the same. Returns litres freed.
func host_compact(peer_id: int, ratio: float) -> float:
	assert(Net.is_host())
	var tracked: float = _loose.get(peer_id, get_litres(peer_id))
	var loose: float = minf(tracked, get_litres(peer_id))
	var freed: float = loose * (1.0 - 1.0 / maxf(ratio, 1.0))
	_loose[peer_id] = 0.0
	if freed > 0.0:
		_set_pack(peer_id, get_litres(peer_id) - freed, get_value(peer_id))
	return freed


## Save / late-join data.
func get_snapshot() -> Dictionary:
	var packs: Dictionary = {}
	var values: Dictionary = {}
	for peer: int in _litres:
		packs[peer] = _litres[peer]
		values[peer] = get_value(peer)
	return {"packs": packs, "values": values}


## Restores get_snapshot() data.
func load_snapshot(data: Dictionary) -> void:
	var packs: Dictionary = data.get("packs", {})
	var values: Dictionary = data.get("values", {})
	for peer: Variant in packs:
		var litres: float = packs[peer]
		var value: float = values.get(peer, litres)
		_on_pack_applied(int(str(peer)), litres, value)


## Lines for the debug overlay's inventory panel.
func debug_lines() -> PackedStringArray:
	var lines: PackedStringArray = PackedStringArray(["capacity %.1f L" % get_capacity()])
	for peer: int in _litres:
		lines.append("peer %d: %.2f L (value %.2f L)" % [peer, _litres[peer], get_value(peer)])
	return lines


func _set_pack(peer_id: int, litres: float, value: float) -> void:
	_on_pack_applied(peer_id, litres, value)
	_on_pack_applied_remote.rpc(peer_id, litres, value)


## Host -> other peers.
@rpc("authority", "call_remote", "reliable")
func _on_pack_applied_remote(peer_id: int, litres: float, value: float) -> void:
	_on_pack_applied(peer_id, litres, value)


## Host -> other peers.
@rpc("authority", "call_remote", "reliable")
func _on_full_warning_applied_remote(peer_id: int) -> void:
	_on_full_warning_applied(peer_id)


## Every peer: announce the pack full warning.
func _on_full_warning_applied(peer_id: int) -> void:
	pack_full_warning.emit(peer_id)


## Every peer: store the new value and tell listeners.
func _on_pack_applied(peer_id: int, litres: float, value: float) -> void:
	_litres[peer_id] = litres
	_value[peer_id] = value
	pack_changed.emit(peer_id, litres, get_capacity())
