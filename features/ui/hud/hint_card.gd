class_name HintCard
extends PanelContainer
## A first-time hint, under the stats card (top right): what the new thing is
## and the key that uses it. Sits in the HUD's right column, so it never
## covers another card. READ-ONLY: listens to GuideHints.

const WIDTH: float = 300.0

var _head: Label = null
var _title: Label = null
var _text: Label = null
var _key_box: HBoxContainer = HBoxContainer.new()
var _off: Label = null
var _tween: Tween = null


func _init() -> void:
	name = "HintCard"
	var style: UiStyleConfig = UiStyle.config()
	add_theme_stylebox_override("panel", UiStyle.panel_box(style.panel, Color(style.cream, 0.5), 12))
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size_flags_horizontal = Control.SIZE_SHRINK_END
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", 5)
	add_child(column)
	_head = UiStyle.new_label("NEW", style.small_size, style.cream)
	column.add_child(_head)
	_title = UiStyle.new_label("", style.text_size + 3, style.ice_blue, true)
	_text = UiStyle.new_label("", style.small_size, style.white)
	_off = UiStyle.new_label("Hints can be turned off in the Pit menu, under Settings.", style.small_size - 2, style.muted)
	for label: Label in [_title, _text, _off]:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.custom_minimum_size = Vector2(WIDTH, 0)
	column.add_child(_title)
	column.add_child(_text)
	column.add_child(_key_box)
	column.add_child(_off)
	visible = false


## Follows the hints.
func bind(hints: GuideHints) -> void:
	hints.hint_changed.connect(_show)


## Title and text shown now, "" while hidden (tests, debug).
func shown() -> String:
	return "%s: %s" % [_title.text, _text.text] if visible else ""


func _show(hint: GuideHint) -> void:
	if _tween != null:
		_tween.kill()
	visible = hint != null
	if hint == null:
		return
	var style: UiStyleConfig = UiStyle.config()
	_head.text = "CAREFUL" if hint.urgent else "NEW"
	_head.add_theme_color_override("font_color", style.warning if hint.urgent else style.cream)
	_title.text = hint.title
	_text.text = hint.text
	_off.visible = GameSettings.current().seen_hints.size() <= 1  # the very first one says how to stop them
	for child: Node in _key_box.get_children():
		child.queue_free()
	_key_box.visible = hint.action != &""
	if hint.action != &"":
		_key_box.add_child(UiStyle.key_row(UiStyle.key_name(hint.action), hint.action_text, style.small_size + 1, style.white))
	modulate.a = 0.0
	_tween = create_tween()
	_tween.tween_property(self, "modulate:a", 1.0, 0.25)
