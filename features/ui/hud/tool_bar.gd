class_name ToolBar
extends VBoxContainer
## Bottom-centre hotbar of the team's owned tools (Avery's UI pass): one
## square slot per tool with its icon (assets/ui/icons/tool_<id>.png) and its
## number key, the held one raised with a cream border and its name above the
## row. READ-ONLY: listens to ToolUser and UpgradeService signals, never
## changes state. Created by Hud.

## Most tools shown at once; with more, the row scrolls with the held tool.
const MAX_SHOWN: int = 11

var _tool_user: ToolUser = null
var _name: Label = null
var _row: HBoxContainer = HBoxContainer.new()


func _ready() -> void:
	anchor_left = 0.5
	anchor_right = 0.5
	anchor_top = 1.0
	anchor_bottom = 1.0
	offset_top = -16.0
	offset_bottom = -16.0
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	grow_vertical = Control.GROW_DIRECTION_BEGIN
	alignment = BoxContainer.ALIGNMENT_END
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style: UiStyleConfig = UiStyle.config()
	_name = UiStyle.new_label("", style.text_size, style.cream, true)
	_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_name)
	_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_row.add_theme_constant_override("separation", 6)
	_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_row)


## Follows this player's tools. Called by Hud.bind_player().
func bind(tool_user: ToolUser) -> void:
	_tool_user = tool_user
	tool_user.equipped.connect(func(_t: ToolDefinition) -> void: _refresh())
	if not GameSession.upgrades.tools_changed.is_connected(_refresh):
		GameSession.upgrades.tools_changed.connect(_refresh)
	_refresh()


## Name of the held tool shown over the bar (tests).
func held_name() -> String:
	return _name.text


func _refresh() -> void:
	for child: Node in _row.get_children():
		child.queue_free()
	if _tool_user == null:
		return
	var owned: Array[ToolDefinition] = _tool_user.owned_tools()
	# Late game (18 tools): show a window around the held tool, "..." for the rest.
	var first: int = clampi(owned.find(_tool_user.tool) - MAX_SHOWN / 2, 0, maxi(0, owned.size() - MAX_SHOWN))
	var last: int = mini(owned.size(), first + MAX_SHOWN)
	var style: UiStyleConfig = UiStyle.config()
	if first > 0:
		_row.add_child(UiStyle.new_label("...", style.text_size, style.muted))
	for i: int in range(first, last):
		# Keys 1-9 pick slots 1-9; later tools are reached with the wheel or Q.
		_row.add_child(_slot(owned[i], str(i + 1) if i < 9 else "", owned[i] == _tool_user.tool))
	if last < owned.size():
		_row.add_child(UiStyle.new_label("...", style.text_size, style.muted))
	_name.text = _tool_user.tool.display_name if _tool_user.tool != null else ""


func _slot(tool: ToolDefinition, key: String, held: bool) -> Control:
	var style: UiStyleConfig = UiStyle.config()
	var size: int = style.slot_size if held else roundi(style.slot_size * 0.82)
	var slot: PanelContainer = PanelContainer.new()
	var box: StyleBoxFlat = UiStyle.panel_box(Color(style.panel, 0.92 if held else 0.7),
			style.cream if held else Color(style.panel_border, 0.25), 4)
	box.set_border_width_all(3 if held else 2)
	slot.add_theme_stylebox_override("panel", box)
	slot.custom_minimum_size = Vector2(size, size)
	slot.size_flags_vertical = Control.SIZE_SHRINK_END
	slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slot.tooltip_text = tool.display_name
	var icon: TextureRect = UiStyle.icon_rect("tool_" + String(tool.id), size - 10)
	if icon.texture == null:  # no icon yet: the tool's initials
		slot.add_child(UiStyle.new_label(tool.display_name.substr(0, 2), style.text_size, style.white, true))
	else:
		icon.modulate = Color.WHITE if held else Color(1, 1, 1, 0.75)
		slot.add_child(icon)
	if key != "":
		var number: Label = UiStyle.new_label(key, style.small_size - 2, style.cream if held else style.white, true)
		number.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		number.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		number.add_theme_constant_override("outline_size", 4)
		slot.add_child(number)
	return slot
