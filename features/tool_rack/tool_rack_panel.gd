class_name ToolRackPanel
extends CanvasLayer
## The tool rack screen, opened with E on the rack beside the tool shop
## (Avery 2026-12-20): one row per tool the team owns, on the hotbar or on
## the rack, each with "Hang on the rack" / "Take back", "Sell to the shop"
## (with the price) and "Delete". Delete asks once more before it goes
## through. Buttons that can't be used are greyed out with the reason
## (ToolRackService.refusal). READ-ONLY: listens to the rack and upgrades,
## calls ToolRackService.request_* only.

## Emitted when the screen opens or closes (the level pauses walking).
signal toggled(is_open: bool)

var _rack: ToolRackService = null
var _root: CenterContainer = CenterContainer.new()
var _list: VBoxContainer = VBoxContainer.new()
var _summary: Label = null
## Tool id whose Delete button was pressed once (asks "Delete for good?").
var _confirm_delete: StringName = &""


func _ready() -> void:
	layer = 20
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.visible = false
	add_child(_root)
	var style: UiStyleConfig = UiStyle.config()
	var panel: PanelContainer = PanelContainer.new()
	_root.add_child(panel)
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	panel.add_child(column)
	var head: HBoxContainer = HBoxContainer.new()
	head.add_child(UiStyle.new_label("Tool rack", 32, style.green, true))
	var spacer: Control = Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(spacer)
	var close_button: Button = Button.new()
	close_button.text = "Close"
	close_button.pressed.connect(close)
	head.add_child(close_button)
	column.add_child(head)
	_summary = UiStyle.new_label("", style.small_size, style.ice_blue)
	column.add_child(_summary)
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(820, 420)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 6)
	scroll.add_child(_list)
	column.add_child(scroll)


## Follows the team's rack and tools.
func bind(rack: ToolRackService) -> void:
	_rack = rack
	rack.rack_changed.connect(_refill)
	GameSession.upgrades.tools_changed.connect(_refill)


## Opens the screen.
func open() -> void:
	_confirm_delete = &""
	_root.visible = true
	_fill()
	toggled.emit(true)


## Closes the screen.
func close() -> void:
	if _root.visible:
		_root.visible = false
		toggled.emit(false)


## True while the screen is showing.
func is_open() -> bool:
	return _root.visible


## One line per tool, "Ice Pick: hotbar" (tests, debug).
func describe() -> PackedStringArray:
	var lines: PackedStringArray = PackedStringArray()
	for tool: ToolDefinition in GameSession.upgrades.get_owned_tools():
		lines.append("%s: %s" % [tool.display_name, "rack" if _rack.is_racked(tool.id) else "hotbar"])
	return lines


func _unhandled_input(event: InputEvent) -> void:
	if _root.visible and (event.is_action_pressed(&"ui_cancel") or event.is_action_pressed(InputActions.TOGGLE_MOUSE)
			or event.is_action_pressed(InputActions.INTERACT)):
		close()
		get_viewport().set_input_as_handled()


func _refill() -> void:
	if _root.visible:
		_fill()


func _fill() -> void:
	for child: Node in _list.get_children():
		_list.remove_child(child)
		child.queue_free()
	var on_rack: int = _rack.racked_tools().size()
	_summary.text = "%d on your hotbar   ·   %d on the rack   ·   the shop pays %d %% of a tool's price" % [
		_rack.hotbar_tools().size(), on_rack, roundi(_rack.config.sell_back_ratio * 100.0)]
	for tool: ToolDefinition in GameSession.upgrades.get_owned_tools():
		_list.add_child(_row(tool))


func _row(tool: ToolDefinition) -> PanelContainer:
	var style: UiStyleConfig = UiStyle.config()
	var racked: bool = _rack.is_racked(tool.id)
	var row: PanelContainer = PanelContainer.new()
	row.add_theme_stylebox_override("panel", UiStyle.panel_box(Color(0.12, 0.22, 0.32, 0.6), Color(0, 0, 0, 0), 8))
	var line: HBoxContainer = HBoxContainer.new()
	line.add_theme_constant_override("separation", 10)
	row.add_child(line)
	line.add_child(UiStyle.icon_rect("tool_%s" % tool.id))
	var names: VBoxContainer = VBoxContainer.new()
	names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	names.add_child(UiStyle.new_label(tool.display_name, style.text_size, style.cream, true))
	names.add_child(UiStyle.new_label("On the rack" if racked else "On your hotbar", style.small_size,
			style.muted if racked else style.ice_blue))
	line.add_child(names)
	if racked:
		line.add_child(_button("Take back", ToolRackService.Action.TAKE, tool.id))
	else:
		line.add_child(_button("Hang on the rack", ToolRackService.Action.STORE, tool.id))
	var price: int = _rack.sell_price(tool.id)
	line.add_child(_button("Sell  %s" % Format.money(price) if price > 0 else "Sell", ToolRackService.Action.SELL, tool.id))
	var confirming: bool = _confirm_delete == tool.id
	line.add_child(_button("Delete for good?" if confirming else "Delete", ToolRackService.Action.DELETE, tool.id))
	return row


func _button(text: String, action: ToolRackService.Action, tool_id: StringName) -> Button:
	var button: Button = Button.new()
	button.text = text
	button.custom_minimum_size.x = 150.0 if action != ToolRackService.Action.DELETE else 190.0  # columns line up
	var why: String = _rack.refusal(action, tool_id)
	button.disabled = why != ""
	button.tooltip_text = why
	button.pressed.connect(func() -> void: _press(action, tool_id))
	return button


func _press(action: ToolRackService.Action, tool_id: StringName) -> void:
	match action:
		ToolRackService.Action.STORE:
			_rack.request_store(tool_id)
		ToolRackService.Action.TAKE:
			_rack.request_take(tool_id)
		ToolRackService.Action.SELL:
			_rack.request_sell(tool_id)
		ToolRackService.Action.DELETE:
			if _confirm_delete != tool_id:
				_confirm_delete = tool_id  # ask once more: deleting can't be undone
				_fill()
				return
			_confirm_delete = &""
			_rack.request_delete(tool_id)
