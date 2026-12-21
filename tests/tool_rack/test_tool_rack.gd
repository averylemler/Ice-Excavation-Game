extends TestCase
## The tool rack (Avery 2026-12-20): tools come off the hotbar onto the
## rack and back, are sold back to the tool shop for part of their price or
## deleted, and the shop sells them again. Starter tools can only be stored,
## the hotbar always keeps a digging tool, and the rack is saved.
## See DECISIONS "Tool rack".

const SEED: int = 4242

var level: Node3D = null
var rack: ToolRackService = null
var user: ToolUser = null


func before_each() -> void:
	level = (load("res://levels/pit_site.tscn") as PackedScene).instantiate() as Node3D
	tree.root.add_child(level)
	await wait_frames(3)
	GameSession.pit.host_start_pit(SEED)
	rack = GameSession.tool_rack
	for id: StringName in [&"tool_spoon", &"tool_chisel", &"tool_ice_pick"]:
		GameSession.upgrades.host_unlock(id)
	await wait_frames(2)
	var players: Array[Node] = level.find_children("*", "PlayerController", true, false)
	user = (players[0] as PlayerController).tool_user if not players.is_empty() else null


func after_each() -> void:
	SaveService.delete_save()
	level.queue_free()
	await wait_frames(2)


func test_store_and_take_back() -> void:
	check(user != null, "a local player")
	if user == null:
		return
	check_eq(user.tool.id, &"ice_pick", "holding the best tool")
	rack.request_store(&"ice_pick")
	check(rack.is_racked(&"ice_pick"), "the ice pick hangs on the rack")
	check(not _ids(user.owned_tools()).has(&"ice_pick"), "and is off the hotbar")
	check(GameSession.upgrades.owns_tool(&"ice_pick"), "the team still owns it")
	check(user.tool.id != &"ice_pick", "the player switched to another tool (%s)" % user.tool.id)
	check(not user.equip(&"ice_pick"), "a racked tool can't be picked with a number key")
	await wait_frames(1)
	var view: ToolRackView = level.find_children("ToolRack", "ToolRackView", true, false)[0] as ToolRackView
	check_eq(view.shown_tools(), PackedStringArray(["ice_pick"]), "the rack shows it on a peg")
	rack.request_take(&"ice_pick")
	check(_ids(user.owned_tools()).has(&"ice_pick"), "back on the hotbar")
	check(user.equip(&"ice_pick"), "and can be held again")


func test_hotbar_keeps_a_digging_tool() -> void:
	for id: StringName in [&"toothpick", &"spoon", &"chisel"]:
		rack.request_store(id)
	check(rack.refusal(ToolRackService.Action.STORE, &"ice_pick") != "", "the last digging tool can't be stored")
	rack.request_store(&"ice_pick")
	check(not rack.is_racked(&"ice_pick"), "so it stays on the hotbar")
	check(rack.refusal(ToolRackService.Action.SELL, &"ice_pick") != "", "nor sold")
	check(rack.refusal(ToolRackService.Action.SELL, &"chisel") == "", "a racked tool can still be sold")


func test_sell_back_and_buy_again() -> void:
	var money: int = GameSession.economy.get_money()
	var cost: int = GameSession.upgrades.get_tool_upgrade(&"ice_pick").cost
	check_eq(rack.sell_price(&"ice_pick"), roundi(cost * rack.config.sell_back_ratio), "half the shop price")
	rack.request_sell(&"ice_pick")
	check(not GameSession.upgrades.owns_tool(&"ice_pick"), "the ice pick is gone")
	check_eq(GameSession.economy.get_money(), money + roundi(cost * 0.5), "and paid back half its price")
	if user != null:
		check(user.tool.id != &"ice_pick", "the player holds another tool")
		check(not _ids(user.owned_tools()).has(&"ice_pick"), "and the hotbar lost it")
	GameSession.economy.host_add_money(cost, &"test")
	GameSession.upgrades.request_buy(&"tool_ice_pick")
	check(GameSession.upgrades.owns_tool(&"ice_pick"), "the shop sells it again")


func test_delete_and_starter_tools() -> void:
	var money: int = GameSession.economy.get_money()
	rack.request_store(&"chisel")
	rack.request_delete(&"chisel")
	check(not GameSession.upgrades.owns_tool(&"chisel"), "deleted")
	check(not rack.is_racked(&"chisel"), "and off the rack")
	check_eq(GameSession.economy.get_money(), money, "no money back")
	check(GameSession.upgrades.owns_tool(&"ice_pick"), "tools bought after it are kept")
	check(rack.refusal(ToolRackService.Action.DELETE, &"toothpick") != "", "the starter toothpick can't be deleted")
	check(rack.refusal(ToolRackService.Action.SELL, &"toothpick") != "", "or sold")
	check_eq(rack.sell_price(&"toothpick"), 0, "it has no price")
	check(rack.refusal(ToolRackService.Action.STORE, &"toothpick") == "", "but it can hang on the rack")


func test_rack_is_saved() -> void:
	rack.request_store(&"spoon")
	var data: Dictionary = rack.get_snapshot()
	rack.request_take(&"spoon")
	rack.load_snapshot(data)
	check(rack.is_racked(&"spoon"), "the spoon is on the rack after loading")
	rack.load_snapshot({})
	check(not rack.is_racked(&"spoon"), "an older save has an empty rack")


func test_panel_asks_before_deleting() -> void:
	var panel: ToolRackPanel = level.find_children("ToolRackPanel", "ToolRackPanel", true, false)[0] as ToolRackPanel
	panel.open()
	check(panel.is_open(), "E on the rack opens the screen")
	check(panel.describe().has("Ice Pick: hotbar"), "it lists the tools (%s)" % ", ".join(panel.describe()))
	panel._press(ToolRackService.Action.DELETE, &"spoon")
	check(GameSession.upgrades.owns_tool(&"spoon"), "the first Delete press only asks")
	panel._press(ToolRackService.Action.DELETE, &"spoon")
	check(not GameSession.upgrades.owns_tool(&"spoon"), "the second one deletes")
	panel.close()


func _ids(tools: Array[ToolDefinition]) -> Array[StringName]:
	var ids: Array[StringName] = []
	for tool: ToolDefinition in tools:
		ids.append(tool.id)
	return ids
