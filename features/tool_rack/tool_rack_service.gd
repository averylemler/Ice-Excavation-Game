class_name ToolRackService
extends Node
## The team's tool rack (Avery 2026-12-20: "the ability for the player to
## edit their inventory and to remove tools. They can either delete the tool
## or put it in [storage] ... like a tool rack. Or they can sell it back to
## the tool shop"). Owns which owned tools hang on the rack instead of the
## hotbar, and sells back or deletes tools: their unlock upgrade is given
## back (UpgradeService.host_revoke), so the shop sells them again at full
## price. Starter tools are free, so they can only be stored. The hotbar
## always keeps one digging tool, so nobody is left unable to dig.
## Shared by the team, like the tools themselves. Saved as section "tool_rack".
## request_* -> _apply_* (host) -> _on_rack_applied (every PC).
## Must NOT change money except through EconomyService.host_add_money.

## Every PC: the tools on the rack changed (stored, taken, sold, loaded).
signal rack_changed()

enum Action { STORE, TAKE, SELL, DELETE }

@export var config: ToolRackConfig

var _racked: Array[StringName] = []


func _ready() -> void:
	assert(config != null, "ToolRackService needs a ToolRackConfig")


## Asks to hang tool `tool_id` on the rack (off the hotbar). Anyone may call.
func request_store(tool_id: StringName) -> void:
	_request(Action.STORE, tool_id)


## Asks to take tool `tool_id` off the rack, back onto the hotbar. Anyone may call.
func request_take(tool_id: StringName) -> void:
	_request(Action.TAKE, tool_id)


## Asks to sell tool `tool_id` back to the tool shop. Anyone may call.
func request_sell(tool_id: StringName) -> void:
	_request(Action.SELL, tool_id)


## Asks to throw tool `tool_id` away (no money back). Anyone may call.
func request_delete(tool_id: StringName) -> void:
	_request(Action.DELETE, tool_id)


## True if the team's tool `tool_id` hangs on the rack.
func is_racked(tool_id: StringName) -> bool:
	return _racked.has(tool_id)


## Owned tools on the rack, in tool ladder order.
func racked_tools() -> Array[ToolDefinition]:
	var list: Array[ToolDefinition] = []
	list.assign(GameSession.upgrades.get_owned_tools().filter(func(t: ToolDefinition) -> bool: return is_racked(t.id)))
	return list


## Owned tools on the hotbar (not on the rack), in tool ladder order.
func hotbar_tools() -> Array[ToolDefinition]:
	var list: Array[ToolDefinition] = []
	list.assign(GameSession.upgrades.get_owned_tools().filter(func(t: ToolDefinition) -> bool: return not is_racked(t.id)))
	return list


## Dollars the shop pays for tool `tool_id`, or 0 if it can't be sold
## (a starter tool, or the team doesn't own it).
func sell_price(tool_id: StringName) -> int:
	var def: UpgradeDefinition = GameSession.upgrades.get_tool_upgrade(tool_id)
	if def == null or not GameSession.upgrades.is_owned(def.id):
		return 0
	return roundi(def.cost * config.sell_back_ratio)


## Why `action` on tool `tool_id` isn't allowed now, or "" if it is. The
## panel greys buttons out with it; the host checks it again.
func refusal(action: Action, tool_id: StringName) -> String:
	var tool: ToolDefinition = ToolCatalog.get_tool(tool_id)
	if tool == null or not GameSession.upgrades.owns_tool(tool_id):
		return "The team doesn't own that tool."
	var racked: bool = is_racked(tool_id)
	match action:
		Action.STORE:
			if racked:
				return "%s is already on the rack." % tool.display_name
		Action.TAKE:
			if not racked:
				return "%s is already on your hotbar." % tool.display_name
			return ""
		Action.SELL, Action.DELETE:
			if tool.starts_owned:
				return "%s is a starter tool: it can't be sold or thrown away, but it can hang on the rack." % tool.display_name
	if not racked and not _another_digger(tool_id):
		return "Keep at least one digging tool on your hotbar."
	return ""


## Save / late-join data.
func get_snapshot() -> Dictionary:
	return {"racked": PackedStringArray(_racked)}


## Restores get_snapshot() data (older saves: an empty rack).
func load_snapshot(data: Dictionary) -> void:
	_racked.clear()
	for id: String in data.get("racked", PackedStringArray()):
		_racked.append(StringName(id))
	rack_changed.emit()


## Lines for the debug overlay's "Tool rack" panel.
func debug_lines() -> PackedStringArray:
	var hotbar: PackedStringArray = PackedStringArray()
	for tool: ToolDefinition in hotbar_tools():
		hotbar.append(String(tool.id))
	return PackedStringArray(["rack: %s" % ", ".join(PackedStringArray(_racked)), "hotbar: %s" % ", ".join(hotbar),
		"sell back at %d %% of the shop price" % roundi(config.sell_back_ratio * 100.0)])


func _request(action: Action, tool_id: StringName) -> void:
	if Net.is_host():
		_apply(Net.local_peer_id(), action, tool_id)
	else:
		_rpc_request.rpc_id(Net.HOST_PEER_ID, action, tool_id)


## Client -> host.
@rpc("any_peer", "call_remote", "reliable")
func _rpc_request(action: int, tool_id: StringName) -> void:
	if Net.is_host():
		_apply(multiplayer.get_remote_sender_id(), action as Action, tool_id)


## HOST ONLY. The only place tools go on or off the rack, or are sold or thrown away.
func _apply(peer_id: int, action: Action, tool_id: StringName) -> void:
	var why: String = refusal(action, tool_id)
	if why != "":
		Net.notify_peer(peer_id, why)
		return
	var tool: ToolDefinition = ToolCatalog.get_tool(tool_id)
	var list: Array[StringName] = _racked.duplicate()
	match action:
		Action.STORE:
			list.append(tool_id)
			Net.notify_peer(peer_id, "%s hangs on the tool rack." % tool.display_name)
		Action.TAKE:
			list.erase(tool_id)
			Net.notify_peer(peer_id, "%s is back on your hotbar." % tool.display_name)
		Action.SELL, Action.DELETE:
			var price: int = sell_price(tool_id) if action == Action.SELL else 0
			list.erase(tool_id)
			_broadcast(list)  # off the rack first, so the tool bar never shows a tool that's gone
			GameSession.upgrades.host_revoke(GameSession.upgrades.get_tool_upgrade(tool_id).id)
			if price > 0:
				GameSession.economy.host_add_money(price, &"sell_tool")
				Net.notify_peer(peer_id, "Sold the %s back to the tool shop for %s." % [tool.display_name, Format.money(price)])
			else:
				Net.notify_peer(peer_id, "Threw the %s away. The tool shop sells it again." % tool.display_name)
			return
	_broadcast(list)


# True if a digging tool other than `tool_id` stays on the hotbar (a tool
# that chips: not a heat tool, not a saw).
func _another_digger(tool_id: StringName) -> bool:
	for tool: ToolDefinition in hotbar_tools():
		if tool.id != tool_id and not tool.melts and not tool.cuts_lines():
			return true
	return false


func _broadcast(list: Array[StringName]) -> void:
	_on_rack_applied(PackedStringArray(list))
	_on_rack_applied_remote.rpc(PackedStringArray(list))


## Host -> other peers.
@rpc("authority", "call_remote", "reliable")
func _on_rack_applied_remote(list: PackedStringArray) -> void:
	_on_rack_applied(list)


## Every PC: the rack now holds exactly `list`.
func _on_rack_applied(list: PackedStringArray) -> void:
	_racked.clear()
	for id: String in list:
		_racked.append(StringName(id))
	rack_changed.emit()
