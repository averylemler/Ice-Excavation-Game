class_name DebugOverlay
extends CanvasLayer
## F3 overlay: one text panel per system. Each system owns its panel by
## providing a `debug_lines() -> PackedStringArray` callable; this file only
## draws them. Stripped from release builds. Must NOT change game state.

const REFRESH_SECONDS: float = 0.2

var _panels: Array[Dictionary] = []  # {"title": String, "lines": Callable}
var _label: Label = Label.new()
var _timer: float = 0.0


func _ready() -> void:
	layer = 50
	visible = false
	var bg: PanelContainer = PanelContainer.new()
	bg.position = Vector2(8, 8)
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = Color(0, 0, 0, 0.6)
	style.set_content_margin_all(8)
	bg.add_theme_stylebox_override("panel", style)
	_label.add_theme_font_size_override("font_size", 13)
	bg.add_child(_label)
	add_child(bg)
	if not OS.is_debug_build():
		queue_free()


## Adds a panel. `lines` must return PackedStringArray.
func register_panel(title: String, lines: Callable) -> void:
	_panels.append({"title": title, "lines": lines})


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(InputActions.DEBUG_OVERLAY):
		visible = not visible
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if not visible:
		return
	_timer -= delta
	if _timer > 0.0:
		return
	_timer = REFRESH_SECONDS
	var text: PackedStringArray = PackedStringArray(["FPS %d   (F3 hide, ~ console)" % Engine.get_frames_per_second()])
	for panel: Dictionary in _panels:
		var lines_fn: Callable = panel["lines"]
		if not lines_fn.is_valid():
			continue
		text.append("== %s ==" % panel["title"])
		var lines: PackedStringArray = lines_fn.call()
		text.append_array(lines)
	_label.text = "\n".join(text)
