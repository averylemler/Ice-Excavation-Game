class_name InventoryService
extends Node
## The pack: how many litres of chipped ice each player is carrying.
## Host-owned. Ice goes in when a carve lands (IceService) and comes out when
## sold (EconomyService). Must NOT change money or ice.

signal pack_changed(peer_id: int, litres: float, capacity: float)
signal pack_full(peer_id: int)

@export var config: InventoryConfig

var _litres: Dictionary[int, float] = {}


func _ready() -> void:
	assert(config != null, "InventoryService needs an InventoryConfig")


## Litres the player is carrying.
func get_litres(peer_id: int) -> float:
	return _litres.get(peer_id, 0.0)


## Pack capacity in litres (base + upgrades).
func get_capacity() -> float:
	if GameSession.upgrades == null:
		return config.base_pack_capacity
	return GameSession.upgrades.get_stat(StatIds.PACK_CAPACITY, config.base_pack_capacity)


## True if the player cannot carry more ice.
func is_full(peer_id: int) -> bool:
	return get_litres(peer_id) >= get_capacity() - 0.001


## HOST ONLY (called from IceService._apply_carve). Adds ice, capped at capacity.
func host_add_ice(peer_id: int, litres: float) -> void:
	assert(Net.is_host())
	var before: float = get_litres(peer_id)
	_set_litres(peer_id, minf(before + litres, get_capacity()))
	if is_full(peer_id) and before < get_capacity() - 0.001:
		pack_full.emit(peer_id)
		Net.notify_peer(peer_id, "Pack full! Sell your ice at the crate.")


## HOST ONLY (called from EconomyService._apply_sell). Removes ice.
func host_remove_ice(peer_id: int, litres: float) -> void:
	assert(Net.is_host())
	_set_litres(peer_id, maxf(get_litres(peer_id) - litres, 0.0))


## Save / late-join data.
func get_snapshot() -> Dictionary:
	var packs: Dictionary = {}
	for peer: int in _litres:
		packs[peer] = _litres[peer]
	return {"packs": packs}


## Restores get_snapshot() data.
func load_snapshot(data: Dictionary) -> void:
	var packs: Dictionary = data.get("packs", {})
	for peer: Variant in packs:
		var litres: float = packs[peer]
		_on_pack_applied(int(str(peer)), litres)


## Lines for the debug overlay's inventory panel.
func debug_lines() -> PackedStringArray:
	var lines: PackedStringArray = PackedStringArray(["capacity %.1f L" % get_capacity()])
	for peer: int in _litres:
		lines.append("peer %d: %.2f L" % [peer, _litres[peer]])
	return lines


func _set_litres(peer_id: int, litres: float) -> void:
	_on_pack_applied(peer_id, litres)
	_on_pack_applied_remote.rpc(peer_id, litres)


## Host -> other peers.
@rpc("authority", "call_remote", "reliable")
func _on_pack_applied_remote(peer_id: int, litres: float) -> void:
	_on_pack_applied(peer_id, litres)


## Every peer: store the new value and tell listeners.
func _on_pack_applied(peer_id: int, litres: float) -> void:
	_litres[peer_id] = litres
	pack_changed.emit(peer_id, litres, get_capacity())
