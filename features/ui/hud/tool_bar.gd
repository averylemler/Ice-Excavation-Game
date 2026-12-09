class_name ToolBar
extends HBoxContainer
## Bottom-centre row of the team's owned tools: "1 Toothpick  2 Spoon ...",
## with the held one highlighted. READ-ONLY: listens to ToolUser and
## UpgradeService signals, never changes state. Created by Hud.

## Most tools shown at once; with more, the row scrolls with the held tool.
const MAX_SHOWN: int = 11
const HELD_COLOR: Color = Color(1.0, 0.92, 0.5)
const OTHER_COLOR: Color = Color(1.0, 1.0, 1.0, 0.55)

var _tool_user: ToolUser = null


func _ready() -> void:
	anchor_left = 0.5
	anchor_right = 0.5
	anchor_top = 1.0
	anchor_bottom = 1.0
	offset_left = 0.0
	offset_right = 0.0
	offset_top = -24.0
	offset_bottom = -24.0
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	grow_vertical = Control.GROW_DIRECTION_BEGIN
	alignment = BoxContainer.ALIGNMENT_CENTER
	add_theme_constant_override("separation", 22)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## Follows this player's tools. Called by Hud.bind_player().
func bind(tool_user: ToolUser) -> void:
	_tool_user = tool_user
	tool_user.equipped.connect(func(_t: ToolDefinition) -> void: _refresh())
	if not GameSession.upgrades.tools_changed.is_connected(_refresh):
		GameSession.upgrades.tools_changed.connect(_refresh)
	_refresh()


func _refresh() -> void:
	for child: Node in get_children():
		child.queue_free()
	if _tool_user == null:
		return
	var owned: Array[ToolDefinition] = _tool_user.owned_tools()
	# Many tools (ladder + heat tools): smaller text so the row fits the screen.
	var crowded: bool = owned.size() > 9
	add_theme_constant_override("separation", 12 if crowded else 22)
	# Late game (18 tools): show a window around the held tool, "..." for the rest.
	var first: int = clampi(owned.find(_tool_user.tool) - MAX_SHOWN / 2, 0, maxi(0, owned.size() - MAX_SHOWN))
	var last: int = mini(owned.size(), first + MAX_SHOWN)
	if first > 0:
		_add_label("...", false, crowded)
	for i: int in range(first, last):
		# Keys 1-9 pick slots 1-9; later tools are reached with the wheel or Q.
		var text: String = ("%d %s" % [i + 1, owned[i].display_name]) if i < 9 else owned[i].display_name
		_add_label(text, owned[i] == _tool_user.tool, crowded)
	if last < owned.size():
		_add_label("...", false, crowded)


func _add_label(text: String, held: bool, crowded: bool) -> void:
	var label: Label = Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", (18 if held else 13) if crowded else (20 if held else 16))
	label.add_theme_color_override("font_color", HELD_COLOR if held else OTHER_COLOR)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 5)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(label)
