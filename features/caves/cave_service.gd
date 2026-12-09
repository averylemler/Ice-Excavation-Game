class_name CaveService
extends Node
## The hidden caves of the pit and their chests. Where the caves are comes
## from the pit's seed (CaveLayout, set by the level on every PC); this
## service owns which chests are open. Each chest holds the next hidden
## upgrade the team doesn't have yet (UpgradeDefinition.hidden, never sold),
## or money once every one is found.
## request_open() -> host _apply_open() (gives the reward) ->
## _on_open_applied() on every PC -> chest_opened. Saved as section "caves"
## (only the open chests), sent to late joiners; reset by a new pit.
## Must NOT carve ice or build nodes (the level and CaveView do).

## Emitted on every PC when a new pit's caves are set (the view rebuilds).
signal caves_changed()
## Emitted on every PC when a chest opens. upgrade_id = &"" when it held money.
## fresh = just now (false when loaded from a save or a join).
signal chest_opened(index: int, upgrade_id: StringName, money: int, by_peer: int, fresh: bool)

@export var config: CaveConfig

## This pit's caves (CaveLayout.place output).
var caves: Array[Dictionary] = []
## Open chests: cave index -> [upgrade id, money].
var opened: Dictionary[int, Array] = {}


func _ready() -> void:
	assert(config != null, "CaveService needs a CaveConfig")


## Every PC: the caves of the pit that was just built (all chests closed).
func set_caves(list: Array[Dictionary]) -> void:
	caves = list
	opened.clear()
	caves_changed.emit()


## True if that cave's chest has been opened.
func is_open(index: int) -> bool:
	return opened.has(index)


## Asks to open a cave's chest. Anyone may call (the chest, when E is pressed).
func request_open(index: int) -> void:
	if Net.is_host():
		_apply_open(Net.local_peer_id(), index)
	else:
		_rpc_request_open.rpc_id(Net.HOST_PEER_ID, index)


## Hidden upgrades the team hasn't found yet.
func hidden_left() -> Array[UpgradeDefinition]:
	var left: Array[UpgradeDefinition] = []
	if GameSession.upgrades == null:
		return left
	for def: UpgradeDefinition in GameSession.upgrades.get_hidden_definitions():
		if not GameSession.upgrades.is_owned(def.id):
			left.append(def)
	return left


## Save / late-join data.
func get_snapshot() -> Dictionary:
	var list: Array = []
	for index: int in opened:
		list.append([index, str(opened[index][0]), opened[index][1]])
	return {"opened": list}


## Restores get_snapshot() data (after set_caves for the same pit).
func load_snapshot(data: Dictionary) -> void:
	opened.clear()
	var list: Array = data.get("opened", [])
	for entry: Variant in list:
		var row: Array = entry as Array
		if row == null or row.size() < 3:
			continue
		var index: int = row[0]
		var upgrade_id: StringName = StringName(str(row[1]))
		var money: int = row[2]
		opened[index] = [upgrade_id, money]
		chest_opened.emit(index, upgrade_id, money, 0, false)


## Lines for the debug overlay's caves panel.
func debug_lines() -> PackedStringArray:
	var lines: PackedStringArray = PackedStringArray(["%d caves, %d chests open, %d hidden upgrades left" % [
		caves.size(), opened.size(), hidden_left().size()]])
	for i: int in caves.size():
		var chest: Vector3 = caves[i]["chest"]
		lines.append("  #%d layer %d chest at %s %s" % [i, caves[i]["layer"], chest.snapped(Vector3.ONE * 0.1),
			("open: %s" % str(opened[i])) if is_open(i) else "closed"])
	return lines


## Client -> host.
@rpc("any_peer", "call_remote", "reliable")
func _rpc_request_open(index: int) -> void:
	if Net.is_host():
		_apply_open(multiplayer.get_remote_sender_id(), index)


## HOST ONLY. The only place a chest is opened and its reward given.
func _apply_open(peer_id: int, index: int) -> void:
	if index < 0 or index >= caves.size() or is_open(index):
		return
	var upgrade_id: StringName = &""
	var money: int = 0
	var left: Array[UpgradeDefinition] = hidden_left()
	if not left.is_empty():
		upgrade_id = left[index % left.size()].id
		GameSession.upgrades.host_unlock(upgrade_id)
	else:
		var layer: int = caves[index]["layer"]
		money = roundi(config.money_reward * _layer_value(layer))
		GameSession.economy.host_add_money(money, &"cave_chest")
	_on_open_applied(index, upgrade_id, money, peer_id)
	_on_open_applied_remote.rpc(index, upgrade_id, money, peer_id)


## Host -> other peers.
@rpc("authority", "call_remote", "reliable")
func _on_open_applied_remote(index: int, upgrade_id: StringName, money: int, peer_id: int) -> void:
	_on_open_applied(index, upgrade_id, money, peer_id)


## Every PC: record the open chest and tell listeners.
func _on_open_applied(index: int, upgrade_id: StringName, money: int, peer_id: int) -> void:
	opened[index] = [upgrade_id, money]
	chest_opened.emit(index, upgrade_id, money, peer_id, true)


func _layer_value(layer: int) -> float:
	var pit: PitService = GameSession.pit
	if pit == null or layer < 0 or layer >= pit.config.layers.size():
		return 1.0
	return pit.config.layers[layer].value_multiplier
