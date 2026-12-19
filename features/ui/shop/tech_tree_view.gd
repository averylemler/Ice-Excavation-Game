class_name TechTreeView
extends ScrollContainer
## The shop's "Tech tree" tab: one row per upgrade line (tools first, then
## heat tools with the Water Canister), each
## step a box that shows owned (green), next to buy (with a Buy button), or
## locked (grey), plus future tools marked "coming later".
## READ-ONLY: reads UpgradeService/ToolCatalog, Buy calls request_buy().

const OWNED: Color = Color(0.25, 0.55, 0.3)
const NEXT: Color = Color(0.2, 0.35, 0.6)
const LOCKED: Color = Color(0.22, 0.24, 0.28)
const LATER: Color = Color(0.3, 0.22, 0.4)

var _rows: VBoxContainer = VBoxContainer.new()


func _ready() -> void:
	horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	_rows.add_theme_constant_override("separation", 14)
	add_child(_rows)


## Rebuilds every row from the current state. Called by ShopPanel.
func refresh() -> void:
	for child: Node in _rows.get_children():
		child.queue_free()
	var up: UpgradeService = GameSession.upgrades
	var tools: HBoxContainer = _row("Tools")
	for tool: ToolDefinition in ToolCatalog.get_ladder():
		var def: UpgradeDefinition = up.get_tool_upgrade(tool.id)
		if def == null:
			_node(tools, tool.display_name, _tool_text(tool), "Start tool", OWNED, null)
		else:
			_upgrade_node(tools, def, _tool_text(tool))
	for tool: ToolDefinition in ToolCatalog.get_coming_later():
		_node(tools, tool.display_name, tool.blurb, "Coming later", LATER, null)
	var heat: HBoxContainer = _row("Heat tools")
	for tool: ToolDefinition in ToolCatalog.get_heat_tools():
		var def: UpgradeDefinition = up.get_tool_upgrade(tool.id)
		if def != null:
			_upgrade_node(heat, def, _tool_text(tool))
			for extra: UpgradeDefinition in _extras_for(def.id):
				_upgrade_node(heat, extra, extra.description)
	for first: UpgradeDefinition in _line_starts():
		var row: HBoxContainer = _row(first.display_name.trim_suffix(" I"))
		var step: UpgradeDefinition = first
		while step != null:
			_upgrade_node(row, step, step.description)
			step = _next_in_line(step.id)


# Blurb plus the deepest layer it cuts and how safe it is next to a find, so
# the trade-off (fast tools hurt finds) shows before buying.
func _tool_text(tool: ToolDefinition) -> String:
	var deepest: String = ""
	if GameSession.pit != null:
		for layer: PitLayer in GameSession.pit.config.layers:
			if layer.min_tool_tier <= tool.tier:
				deepest = layer.display_name
	var cuts: String = ("\nCuts down to %s" % deepest) if deepest != "" else ""
	return "%s%s\n%s" % [tool.blurb, cuts, tool.find_safety()]


func _line_starts() -> Array[UpgradeDefinition]:
	var starts: Array[UpgradeDefinition] = []
	for def: UpgradeDefinition in GameSession.upgrades.get_all_definitions():
		if def.requires == &"" and def.unlocks_tool == &"":
			starts.append(def)
	return starts


# Non-tool upgrades that hang off a tool (the Water Canister needs the hair dryer).
func _extras_for(tool_upgrade_id: StringName) -> Array[UpgradeDefinition]:
	var list: Array[UpgradeDefinition] = []
	for def: UpgradeDefinition in GameSession.upgrades.get_all_definitions():
		if def.requires == tool_upgrade_id and def.unlocks_tool == &"":
			list.append(def)
	return list


func _next_in_line(id: StringName) -> UpgradeDefinition:
	for def: UpgradeDefinition in GameSession.upgrades.get_all_definitions():
		if def.requires == id:
			return def
	return null


func _upgrade_node(row: HBoxContainer, def: UpgradeDefinition, text: String) -> void:
	var up: UpgradeService = GameSession.upgrades
	if up.is_owned(def.id):
		_node(row, def.display_name, text, "Owned", OWNED, null)
	elif not up.depth_allows(def):
		_node(row, def.display_name, text, "Dig %.0f m" % def.min_depth, LOCKED, null)
	elif def.requires == &"" or up.is_owned(def.requires):
		_node(row, def.display_name, text, Format.money(def.cost), NEXT, def)
	else:
		_node(row, def.display_name, text, Format.money(def.cost), LOCKED, null)


func _row(title: String) -> HBoxContainer:
	var label: Label = Label.new()
	label.text = title
	label.theme_type_variation = &"TitleLabel"  # line names in the title font (Avery)
	label.add_theme_font_size_override("font_size", 20)
	_rows.add_child(label)
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	_rows.add_child(row)
	return row


## One box in a row. `buy` = the upgrade to buy from here, or null.
func _node(row: HBoxContainer, title: String, text: String, status: String, color: Color, buy: UpgradeDefinition) -> void:
	if row.get_child_count() > 0:
		var arrow: Label = Label.new()
		arrow.text = ">"
		arrow.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		row.add_child(arrow)
	var panel: PanelContainer = PanelContainer.new()
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(6)
	style.set_content_margin_all(8)
	panel.add_theme_stylebox_override("panel", style)
	panel.custom_minimum_size = Vector2(150, 0)
	var box: VBoxContainer = VBoxContainer.new()
	var name_label: Label = Label.new()
	name_label.text = title
	name_label.theme_type_variation = &"TitleLabel"  # upgrade names in the title font (Avery)
	name_label.add_theme_font_size_override("font_size", 17)
	box.add_child(name_label)
	var info: Label = Label.new()
	info.text = text
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.custom_minimum_size = Vector2(134, 0)
	info.add_theme_font_size_override("font_size", 12)
	info.modulate = Color(1, 1, 1, 0.75)
	box.add_child(info)
	var status_label: Label = Label.new()
	status_label.text = status
	box.add_child(status_label)
	if buy != null:
		var button: Button = Button.new()
		button.text = "Buy"
		button.disabled = GameSession.economy.get_money() < buy.cost
		button.pressed.connect(GameSession.upgrades.request_buy.bind(buy.id))
		box.add_child(button)
	panel.add_child(box)
	row.add_child(panel)
