class_name UpgradeService
extends Node
## Owns which upgrades the team has bought and computes final stats
## (base stats + owned upgrade modifiers). Upgrades are shared by the team.
## Buying asks EconomyService to take the money first. A tool's upgrade can
## be given back when the tool is sold or deleted (host_revoke, ToolRackService).
## Must NOT change money directly or touch ice.

signal upgrade_purchased(upgrade_id: StringName)
## Emitted on every peer when the team gave an upgrade back (a tool sold or
## deleted at the tool rack, ToolRackService).
signal upgrade_revoked(upgrade_id: StringName)
## Emitted on every peer when final stats may have changed.
signal stats_changed()
## Emitted on every peer when the team's set of tools changed (a tool was
## bought, or a save was loaded). ToolUser then holds the best tool.
signal tools_changed()

const UPGRADES_DIR: String = "res://data/upgrades"

## More folders of upgrades for this level only (the open pit adds its
## machines from res://data/upgrades/pit). Set in the level scene.
@export var extra_upgrade_dirs: PackedStringArray = PackedStringArray()
## Categories and card sizes of the shop's tech tree.
@export var tech_tree: TechTreeConfig = preload("res://data/tech_tree/tech_tree_config.tres")

var _definitions: Dictionary[StringName, UpgradeDefinition] = {}
var _owned: Array[StringName] = []
var _debug_text: PackedStringArray = PackedStringArray()  # last debug_lines(), for _debug_owned
var _debug_owned: int = 0


func _ready() -> void:
	var dirs: PackedStringArray = PackedStringArray([UPGRADES_DIR])
	dirs.append_array(extra_upgrade_dirs)
	for dir: String in dirs:
		for res: Resource in ResourceCatalog.load_all(dir):
			var def: UpgradeDefinition = res as UpgradeDefinition
			if def != null:
				_definitions[def.id] = def
	Log.info(&"upgrades", "Loaded %d upgrade definitions" % _definitions.size())


## Asks to buy an upgrade. Anyone may call. Result arrives via upgrade_purchased.
func request_buy(upgrade_id: StringName) -> void:
	if Net.is_host():
		_apply_buy(Net.local_peer_id(), upgrade_id)
	else:
		_rpc_request_buy.rpc_id(Net.HOST_PEER_ID, upgrade_id)


## All upgrade definitions sold in the shop, sorted by cost (hidden cave
## upgrades are left out: get_hidden_definitions()).
func get_all_definitions() -> Array[UpgradeDefinition]:
	var list: Array[UpgradeDefinition] = []
	for def: UpgradeDefinition in _definitions.values():
		if not def.hidden:
			list.append(def)
	list.sort_custom(func(a: UpgradeDefinition, b: UpgradeDefinition) -> bool: return a.cost < b.cost)
	return list


## Shop upgrades in tech tree category `category_id`, sorted by cost.
func get_category_definitions(category_id: StringName) -> Array[UpgradeDefinition]:
	var list: Array[UpgradeDefinition] = []
	for def: UpgradeDefinition in get_all_definitions():
		if def.category == category_id:
			list.append(def)
	return list


## True if `def` can be bought now apart from money: not owned, the upgrade
## it needs is owned, and the team dug deep enough.
func can_unlock(def: UpgradeDefinition) -> bool:
	return not is_owned(def.id) and (def.requires == &"" or is_owned(def.requires)) and depth_allows(def)


## Upgrades only found in caves, sorted by id.
func get_hidden_definitions() -> Array[UpgradeDefinition]:
	var list: Array[UpgradeDefinition] = []
	for def: UpgradeDefinition in _definitions.values():
		if def.hidden:
			list.append(def)
	list.sort_custom(func(a: UpgradeDefinition, b: UpgradeDefinition) -> bool: return String(a.id) < String(b.id))
	return list


## The upgrade definition with this id, or null.
func get_definition(upgrade_id: StringName) -> UpgradeDefinition:
	return _definitions.get(upgrade_id, null)


## True if the team can use this tool (it starts owned, or its upgrade is bought).
func owns_tool(tool_id: StringName) -> bool:
	var tool: ToolDefinition = ToolCatalog.get_tool(tool_id)
	if tool == null:
		return false
	if tool.starts_owned:
		return true
	for id: StringName in _owned:
		var def: UpgradeDefinition = _definitions.get(id, null)
		if def != null and def.unlocks_tool == tool_id:
			return true
	return false


## Tools the team can use, toothpick first.
func get_owned_tools() -> Array[ToolDefinition]:
	var list: Array[ToolDefinition] = []
	for tool: ToolDefinition in ToolCatalog.get_all():
		if owns_tool(tool.id):
			list.append(tool)
	return list


## The upgrade that unlocks this tool, or null (for starting tools).
func get_tool_upgrade(tool_id: StringName) -> UpgradeDefinition:
	for def: UpgradeDefinition in _definitions.values():
		if def.unlocks_tool == tool_id:
			return def
	return null


## True if the team owns this upgrade.
func is_owned(upgrade_id: StringName) -> bool:
	return _owned.has(upgrade_id)


## Final stats for a tool, with all owned upgrades applied.
func get_tool_stats(tool: ToolDefinition) -> Dictionary[StringName, float]:
	return StatBlock.apply(tool.base_stats(), _owned_modifiers())


## Final value of one stat given its base value (e.g. pack capacity).
func get_stat(stat: StringName, base_value: float) -> float:
	var base: Dictionary[StringName, float] = {stat: base_value}
	return StatBlock.apply(base, _owned_modifiers())[stat]


## Save / late-join data.
func get_snapshot() -> Dictionary:
	return {"owned": PackedStringArray(_owned)}


## Restores get_snapshot() data.
func load_snapshot(data: Dictionary) -> void:
	_owned.clear()
	var owned: PackedStringArray = data.get("owned", PackedStringArray())
	for id: String in owned:
		_owned.append(StringName(id))
	stats_changed.emit()
	tools_changed.emit()


## Host only: gives an upgrade for free (cheat `unlock_upgrade`).
func host_unlock(upgrade_id: StringName) -> void:
	if Net.is_host() and _definitions.has(upgrade_id) and not is_owned(upgrade_id):
		_grant(upgrade_id)


## HOST ONLY (ToolRackService._apply_sell / _apply_delete). Takes an owned
## upgrade away from the team on every PC; it can be bought again in the
## shop. Upgrades bought after it stay owned.
func host_revoke(upgrade_id: StringName) -> void:
	assert(Net.is_host())
	if is_owned(upgrade_id):
		Log.info(&"upgrades", "Revoked '%s'" % upgrade_id)
		_on_revoke_applied(upgrade_id)
		_on_revoke_applied_remote.rpc(upgrade_id)


## Lines for the debug overlay's upgrades panel.
func debug_lines() -> PackedStringArray:
	# Sorting the whole tree takes about 5 ms and F3 asks five times a second:
	# only when what the team owns has changed (BUGS B-052).
	if _debug_owned == _owned.hash() and not _debug_text.is_empty():
		return _debug_text
	_debug_owned = _owned.hash()
	var tools: PackedStringArray = PackedStringArray()
	for tool: ToolDefinition in get_owned_tools():
		tools.append(String(tool.id))
	var per_category: PackedStringArray = PackedStringArray()
	for category: TechCategory in tech_tree.categories:
		var defs: Array[UpgradeDefinition] = get_category_definitions(category.id)
		var owned: int = defs.filter(func(d: UpgradeDefinition) -> bool: return is_owned(d.id)).size()
		per_category.append("%s %d/%d" % [category.display_name, owned, defs.size()])
	_debug_text = PackedStringArray(["owned: %s" % str(_owned), "tools: %s" % ", ".join(tools),
			"tree: %s" % ", ".join(per_category)])
	return _debug_text


## Client -> host. Any peer may call; runs on host only.
@rpc("any_peer", "call_remote", "reliable")
func _rpc_request_buy(upgrade_id: StringName) -> void:
	if Net.is_host():
		_apply_buy(multiplayer.get_remote_sender_id(), upgrade_id)


## True if the team dug deep enough for `def` (its depth milestone).
func depth_allows(def: UpgradeDefinition) -> bool:
	return def.min_depth <= 0.0 or (GameSession.milestones != null and GameSession.milestones.depth_reached() >= def.min_depth)


## HOST ONLY. The only place upgrades are bought.
func _apply_buy(peer_id: int, upgrade_id: StringName) -> void:
	var def: UpgradeDefinition = _definitions.get(upgrade_id, null)
	if def == null:
		Log.warn(&"upgrades", "Unknown upgrade '%s'" % upgrade_id)
		return
	if is_owned(upgrade_id):
		Net.notify_peer(peer_id, "You already own %s." % def.display_name)
		return
	if def.requires != &"" and not is_owned(def.requires):
		Net.notify_peer(peer_id, "Requires another upgrade first.")
		return
	if not depth_allows(def):
		Net.notify_peer(peer_id, "%s unlocks when you dig %.0f m deep." % [def.display_name, def.min_depth])
		return
	if not GameSession.economy.host_try_spend(def.cost, &"buy_upgrade"):
		Net.notify_peer(peer_id, "Not enough money for %s." % def.display_name)
		return
	_grant(upgrade_id)
	Net.notify_peer(peer_id, "Bought %s!" % def.display_name)


func _grant(upgrade_id: StringName) -> void:
	Log.info(&"upgrades", "Granted '%s'" % upgrade_id)
	_on_upgrade_applied(upgrade_id)
	_on_upgrade_applied_remote.rpc(upgrade_id)


## Host -> other peers.
@rpc("authority", "call_remote", "reliable")
func _on_upgrade_applied_remote(upgrade_id: StringName) -> void:
	_on_upgrade_applied(upgrade_id)


## Every peer: record the upgrade and tell listeners.
func _on_upgrade_applied(upgrade_id: StringName) -> void:
	if not _owned.has(upgrade_id):
		_owned.append(upgrade_id)
	upgrade_purchased.emit(upgrade_id)
	stats_changed.emit()
	var def: UpgradeDefinition = _definitions.get(upgrade_id, null)
	if def != null and def.unlocks_tool != &"":
		tools_changed.emit()


## Host -> other peers.
@rpc("authority", "call_remote", "reliable")
func _on_revoke_applied_remote(upgrade_id: StringName) -> void:
	_on_revoke_applied(upgrade_id)


## Every peer: forget the upgrade and tell listeners.
func _on_revoke_applied(upgrade_id: StringName) -> void:
	_owned.erase(upgrade_id)
	upgrade_revoked.emit(upgrade_id)
	stats_changed.emit()
	var def: UpgradeDefinition = _definitions.get(upgrade_id, null)
	if def != null and def.unlocks_tool != &"":
		tools_changed.emit()


func _owned_modifiers() -> Array[StatModifier]:
	var mods: Array[StatModifier] = []
	for id: StringName in _owned:
		var def: UpgradeDefinition = _definitions.get(id, null)
		if def != null:
			mods.append_array(def.modifiers)
	return mods
