extends SceneTree
## Dev tool: builds the menu theme data/ui/ui_theme.tres from the fonts and
## colours in data/ui/ui_style.tres (rounded frosty buttons and panels,
## Quicksand text, Lilita One titles). project.godot uses that theme for every
## Control. Run it again after changing ui_style.tres:
##   godot --headless --path . -s res://tools/make_ui_theme.gd

const OUT: String = "res://data/ui/ui_theme.tres"


func _initialize() -> void:
	var style: UiStyleConfig = load("res://data/ui/ui_style.tres") as UiStyleConfig
	var theme: Theme = Theme.new()
	theme.default_font = style.body_font
	theme.default_font_size = style.text_size
	_labels(theme, style)
	_buttons(theme, style)
	_panels(theme, style)
	_bars(theme, style)
	var err: Error = ResourceSaver.save(theme, OUT)
	print("saved %s: %s" % [OUT, error_string(err)])
	quit(0 if err == OK else 1)


func _box(fill: Color, border: Color, radius: int, margin: Vector2 = Vector2(14, 8), width: int = 2) -> StyleBoxFlat:
	var box: StyleBoxFlat = StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = border
	box.set_border_width_all(width)
	box.set_corner_radius_all(radius)
	box.content_margin_left = margin.x
	box.content_margin_right = margin.x
	box.content_margin_top = margin.y
	box.content_margin_bottom = margin.y
	box.anti_aliasing = true
	return box


func _labels(theme: Theme, s: UiStyleConfig) -> void:
	theme.set_color(&"font_color", &"Label", s.white)
	theme.set_color(&"font_outline_color", &"Label", s.outline)
	theme.set_constant(&"outline_size", &"Label", 0)
	theme.set_color(&"default_color", &"RichTextLabel", s.white)
	theme.set_font(&"bold_font", &"RichTextLabel", s.bold_font)
	# A title label: add_theme_type_variation("TitleLabel").
	theme.set_type_variation(&"TitleLabel", &"Label")
	theme.set_font(&"font", &"TitleLabel", s.title_font)
	theme.set_font_size(&"font_size", &"TitleLabel", 28)
	theme.set_color(&"font_color", &"TitleLabel", s.cream)


func _buttons(theme: Theme, s: UiStyleConfig) -> void:
	var r: int = s.corner_radius - 2
	var normal: StyleBoxFlat = _box(Color(0.12, 0.24, 0.36, 0.95), Color(s.ice_blue, 0.45), r)
	normal.border_width_bottom = 4
	var hover: StyleBoxFlat = _box(Color(0.18, 0.34, 0.48, 1.0), s.ice_blue, r)
	hover.border_width_bottom = 4
	var pressed: StyleBoxFlat = _box(Color(0.09, 0.19, 0.29, 1.0), s.cream, r)
	var disabled: StyleBoxFlat = _box(Color(0.1, 0.15, 0.2, 0.7), Color(s.muted, 0.3), r)
	var focus: StyleBoxFlat = _box(Color(0, 0, 0, 0), s.cream, r)
	for type: StringName in [&"Button", &"OptionButton", &"CheckBox", &"CheckButton"]:
		theme.set_stylebox(&"normal", type, normal)
		theme.set_stylebox(&"hover", type, hover)
		theme.set_stylebox(&"pressed", type, pressed)
		theme.set_stylebox(&"hover_pressed", type, pressed)
		theme.set_stylebox(&"disabled", type, disabled)
		theme.set_stylebox(&"focus", type, focus)
		theme.set_color(&"font_color", type, s.white)
		theme.set_color(&"font_hover_color", type, s.cream)
		theme.set_color(&"font_pressed_color", type, s.cream)
		theme.set_color(&"font_focus_color", type, s.white)
		theme.set_color(&"font_disabled_color", type, s.muted)
	theme.set_font(&"font", &"Button", s.bold_font)
	# The selected tab and the rest.
	var tab_on: StyleBoxFlat = _box(Color(0.14, 0.28, 0.4, 1.0), s.ice_blue, r, Vector2(16, 6))
	var tab_off: StyleBoxFlat = _box(Color(0.08, 0.15, 0.23, 0.9), Color(s.ice_blue, 0.25), r, Vector2(16, 6))
	theme.set_stylebox(&"tab_selected", &"TabContainer", tab_on)
	theme.set_stylebox(&"tab_unselected", &"TabContainer", tab_off)
	theme.set_stylebox(&"tab_hovered", &"TabContainer", tab_on)
	theme.set_color(&"font_selected_color", &"TabContainer", s.cream)
	theme.set_color(&"font_unselected_color", &"TabContainer", s.ice_blue)
	theme.set_color(&"font_hovered_color", &"TabContainer", s.white)
	theme.set_font(&"font", &"TabContainer", s.bold_font)
	theme.set_constant(&"side_margin", &"TabContainer", 6)


func _panels(theme: Theme, s: UiStyleConfig) -> void:
	var panel: StyleBoxFlat = _box(s.panel, s.panel_border, s.corner_radius, Vector2(18, 16))
	theme.set_stylebox(&"panel", &"PanelContainer", panel)
	theme.set_stylebox(&"panel", &"Panel", panel)
	theme.set_stylebox(&"panel", &"TabContainer", _box(s.panel, s.panel_border, s.corner_radius, Vector2(18, 14)))
	theme.set_stylebox(&"panel", &"PopupMenu", _box(Color(s.panel, 0.97), s.panel_border, 8, Vector2(8, 6)))
	theme.set_stylebox(&"panel", &"TooltipPanel", _box(Color(s.panel, 0.97), s.panel_border, 8, Vector2(10, 6)))
	theme.set_color(&"font_color", &"PopupMenu", s.white)
	theme.set_color(&"font_hover_color", &"PopupMenu", s.cream)
	theme.set_stylebox(&"hover", &"PopupMenu", _box(Color(0.18, 0.34, 0.48, 1.0), Color(0, 0, 0, 0), 6, Vector2(8, 4), 0))
	var field: StyleBoxFlat = _box(Color(0.04, 0.09, 0.15, 0.95), Color(s.ice_blue, 0.4), 8, Vector2(10, 6))
	theme.set_stylebox(&"normal", &"LineEdit", field)
	theme.set_stylebox(&"focus", &"LineEdit", _box(Color(0, 0, 0, 0), s.cream, 8))
	theme.set_color(&"font_color", &"LineEdit", s.white)
	var line: StyleBoxLine = StyleBoxLine.new()
	line.color = Color(s.ice_blue, 0.3)
	line.thickness = 2
	theme.set_stylebox(&"separator", &"HSeparator", line)


func _bars(theme: Theme, s: UiStyleConfig) -> void:
	theme.set_stylebox(&"background", &"ProgressBar", _box(Color(0.03, 0.07, 0.12, 0.85), Color(s.ice_blue, 0.35), 7, Vector2.ZERO))
	theme.set_stylebox(&"fill", &"ProgressBar", _box(s.ice_blue, Color(0, 0, 0, 0), 7, Vector2.ZERO, 0))
	theme.set_color(&"font_color", &"ProgressBar", s.white)
	var track: StyleBoxFlat = _box(Color(0.03, 0.07, 0.12, 0.9), Color(s.ice_blue, 0.35), 6, Vector2(0, 3))
	var fill: StyleBoxFlat = _box(s.ice_blue, Color(0, 0, 0, 0), 6, Vector2(0, 3), 0)
	theme.set_stylebox(&"slider", &"HSlider", track)
	theme.set_stylebox(&"grabber_area", &"HSlider", fill)
	theme.set_stylebox(&"grabber_area_highlight", &"HSlider", fill)
	var grab: StyleBoxFlat = _box(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 0)
	theme.set_stylebox(&"grabber_area", &"VScrollBar", grab)
	var scroll: StyleBoxFlat = _box(Color(0.03, 0.07, 0.12, 0.5), Color(0, 0, 0, 0), 6, Vector2(5, 5), 0)
	var thumb: StyleBoxFlat = _box(Color(s.ice_blue, 0.6), Color(0, 0, 0, 0), 6, Vector2(5, 5), 0)
	theme.set_stylebox(&"scroll", &"VScrollBar", scroll)
	theme.set_stylebox(&"grabber", &"VScrollBar", thumb)
	theme.set_stylebox(&"grabber_highlight", &"VScrollBar", thumb)
	theme.set_stylebox(&"grabber_pressed", &"VScrollBar", thumb)
