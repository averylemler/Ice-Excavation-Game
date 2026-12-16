class_name DayClock
extends PanelContainer
## The small clock in the bottom-right corner: which day it is, the time, and
## how long until sunset or sunrise. Read-only UI: reads DayNightService.

var _clock: DayNightService = null
var _label: Label = Label.new()
var _wait: float = 0.0


## Shows `clock`.
func bind(clock: DayNightService) -> void:
	_clock = clock
	_update()


## The text shown, e.g. "Day 2  14:30  (sunset in 3 min)".
func text() -> String:
	if _clock == null:
		return ""
	var left: float = _clock.seconds_to_change()
	var minutes: int = ceili(left / 60.0)
	var until: String = "%s in %d min" % ["sunrise" if _clock.is_night() else "sunset", minutes] \
			if left >= 60.0 else "%s soon" % ("sunrise" if _clock.is_night() else "sunset")
	return "%s %d  %s  (%s)" % ["Night" if _clock.is_night() else "Day", _clock.day(), _clock.clock_text(), until]


func _ready() -> void:
	name = "DayClock"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	grow_horizontal = Control.GROW_DIRECTION_BEGIN
	grow_vertical = Control.GROW_DIRECTION_BEGIN
	offset_left = -10.0
	offset_right = -14.0
	offset_top = -10.0
	offset_bottom = -14.0
	var box: StyleBoxFlat = StyleBoxFlat.new()
	box.bg_color = Color(0.05, 0.08, 0.14, 0.55)
	box.set_corner_radius_all(6)
	box.content_margin_left = 10.0
	box.content_margin_right = 10.0
	box.content_margin_top = 4.0
	box.content_margin_bottom = 4.0
	add_theme_stylebox_override(&"panel", box)
	_label.add_theme_font_size_override(&"font_size", 16)
	add_child(_label)


func _process(delta: float) -> void:
	_wait -= delta
	if _wait <= 0.0:
		_wait = 0.5
		_update()


func _update() -> void:
	_label.text = text()
	var night: bool = _clock != null and _clock.is_night()
	_label.add_theme_color_override(&"font_color", Color(0.75, 0.82, 1.0) if night else Color(1.0, 0.93, 0.75))
