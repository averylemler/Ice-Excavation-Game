class_name GoalCard
extends PanelContainer
## The next goal, under the pit card (top left): what to do, the key for it,
## a progress bar, and an arrow with the distance to where it is. Turns green
## with "Done!" for a moment when a goal is finished. Sits in PitHud's column,
## so it never covers another card. Turned off in Settings (GameSettings.next_goal).
## READ-ONLY: listens to Guide.

const WIDTH: float = 300.0

var _guide: Guide = null
var _config: GuideConfig = null
var _head: Label = null
var _title: Label = null
var _text: Label = null
var _key_box: HBoxContainer = HBoxContainer.new()
var _bar: ProgressBar = ProgressBar.new()
var _count: Label = null
var _way: HBoxContainer = HBoxContainer.new()
var _arrow: Polygon2D = Polygon2D.new()
var _metres: Label = null
var _done_left: float = 0.0
var _key_shown: String = ""


func _init() -> void:
	name = "GoalCard"
	var style: UiStyleConfig = UiStyle.config()
	add_theme_stylebox_override("panel", UiStyle.panel_box(style.panel, style.panel_border, 12))
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", 5)
	column.custom_minimum_size = Vector2(WIDTH, 0)
	add_child(column)
	var top: HBoxContainer = HBoxContainer.new()
	column.add_child(top)
	_head = UiStyle.new_label("", style.small_size, style.ice_blue)
	_head.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(_head)
	_way.add_theme_constant_override("separation", 6)
	top.add_child(_way)
	var holder: Control = Control.new()
	holder.custom_minimum_size = Vector2(18, 18)
	_way.add_child(holder)
	_arrow.polygon = PackedVector2Array([Vector2(0, -9), Vector2(7, 8), Vector2(0, 4), Vector2(-7, 8)])
	_arrow.color = GoalMarker.GOLD
	_arrow.position = Vector2(9, 11)
	holder.add_child(_arrow)
	_metres = UiStyle.new_label("", style.small_size, style.cream)
	_way.add_child(_metres)
	_title = UiStyle.new_label("", style.text_size + 3, style.cream, true)
	column.add_child(_title)
	_text = UiStyle.new_label("", style.small_size, style.white)
	for label: Label in [_title, _text]:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.custom_minimum_size = Vector2(WIDTH, 0)
	column.add_child(_text)
	column.add_child(_key_box)
	_bar.custom_minimum_size = Vector2(0, 10)
	_bar.show_percentage = false
	_bar.max_value = 1.0
	_bar.step = 0.001
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(_bar)
	_count = UiStyle.new_label("", style.small_size, style.cream)
	column.add_child(_count)
	visible = false


## Follows the guide.
func bind(guide: Guide, config: GuideConfig) -> void:
	_guide = guide
	_config = config
	guide.changed.connect(_refresh)
	guide.goal_done.connect(_on_done)
	GameSettings.current().changed.connect(_refresh)  # on or off, lbs / kg


## Points the small arrow: `angle` clockwise from straight ahead (radians) and
## how far (m). INF hides it.
func set_way(angle: float, metres: float) -> void:
	_way.visible = is_finite(metres) and _done_left <= 0.0
	if _way.visible:
		_arrow.rotation = angle
		_metres.text = "%d m" % roundi(metres)


## Title and text shown now, "" while hidden (tests, debug).
func shown() -> String:
	return "%s: %s" % [_title.text, _text.text] if visible else ""


func _process(delta: float) -> void:
	if _done_left > 0.0:
		_done_left -= delta
		if _done_left <= 0.0:
			_refresh()


func _on_done(goal: GuideGoal) -> void:
	_done_left = _config.done_seconds
	var style: UiStyleConfig = UiStyle.config()
	_head.text = "DONE!"
	_head.add_theme_color_override("font_color", style.green)
	_title.text = goal.title
	_title.add_theme_color_override("font_color", style.green)
	for part: Control in [_text, _key_box, _bar, _count, _way]:
		part.visible = false


func _refresh() -> void:
	visible = GameSettings.current().next_goal and (_guide.goal != null or _done_left > 0.0)
	if not visible or _done_left > 0.0:
		return
	var style: UiStyleConfig = UiStyle.config()
	var urgent: bool = _guide.goal.urgent
	_head.text = "DO THIS NOW" if urgent else "NEXT GOAL"
	_head.add_theme_color_override("font_color", style.warning if urgent else style.ice_blue)
	_title.text = _guide.goal.title
	_title.add_theme_color_override("font_color", style.cream)
	_text.text = _guide.text()
	_text.visible = true
	_show_key()
	var progress: String = _guide.progress_text()
	_bar.visible = progress != ""
	_bar.value = _guide.progress_share()
	_count.visible = progress != ""
	_count.text = progress


func _show_key() -> void:
	var action: StringName = _guide.action()
	_key_box.visible = action != &""
	var now: String = "%s|%s" % [action, _guide.action_text()]
	if now == _key_shown:
		return
	_key_shown = now
	for child: Node in _key_box.get_children():
		child.queue_free()
	if action != &"":
		var style: UiStyleConfig = UiStyle.config()
		_key_box.add_child(UiStyle.key_row(UiStyle.key_name(action), _guide.action_text(), style.small_size + 1, style.white))
