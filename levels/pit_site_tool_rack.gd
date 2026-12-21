class_name PitSiteToolRack
extends Node
## Wires the tool rack into the pit level (Avery 2026-12-20: take tools off
## the hotbar, store them on a rack, sell them back to the tool shop or
## delete them). Makes the ToolRackService (under Services, so its RPC path
## is the same on every PC), registers it with GameSession, puts the rack
## beside the tool shop table (as its child, so it moves with the shop),
## makes the rack screen and registers the "Tool rack" debug panel and
## cheats. Owned by levels/pit_site.gd. Must NOT contain gameplay rules.

## Emitted when the rack screen opens or closes (the level pauses walking).
signal menu_toggled(is_open: bool)

const CONFIG: ToolRackConfig = preload("res://data/tool_rack/tool_rack_config.tres")

var rack: ToolRackService = ToolRackService.new()
var view: ToolRackView = ToolRackView.new()
var panel: ToolRackPanel = ToolRackPanel.new()


## Makes everything. Call right after GameSession.begin() and before the
## local player spawns (its ToolUser follows the rack).
func setup(services: Node, shop_table: Node3D, overlay: DebugOverlay, console: CheatConsole) -> void:
	name = "ToolRack"
	rack.name = "ToolRackService"
	rack.config = CONFIG
	services.add_child(rack)
	GameSession.tool_rack = rack
	shop_table.add_child(view)
	view.build(CONFIG, rack)
	panel.name = "ToolRackPanel"
	add_child(panel)
	panel.bind(rack)
	view.interacted.connect(panel.open)
	panel.toggled.connect(func(on: bool) -> void: menu_toggled.emit(on))
	overlay.register_panel("Tool rack", rack.debug_lines)
	ToolRackCheats.register(console, rack, panel)


## True while the rack screen is up.
func menu_open() -> bool:
	return panel.is_open()
