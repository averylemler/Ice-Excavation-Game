class_name DebugOverlay
extends CanvasLayer
## F3 overlay: one text panel per system. Each system owns its panel by
## providing a `debug_lines() -> PackedStringArray` callable; this file only
## draws them. Stripped from release builds. Must NOT change game state.

const REFRESH_SECONDS: float = 0.2

var _panels: Array[Dictionary] = []  # {"title": String, "lines": Callable, "label": Label}
var _box: VBoxContainer = VBoxContainer.new()
var _fps: Label = Label.new()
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
	_box.add_theme_constant_override("separation", 0)
	bg.add_child(_box)
	_add_label(_fps)
	add_child(bg)
	if not OS.is_debug_build():
		queue_free()


## Adds a panel. `lines` must return PackedStringArray.
func register_panel(title: String, lines: Callable) -> void:
	var label: Label = Label.new()
	_add_label(label)
	_panels.append({"title": title, "lines": lines, "label": label})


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
	_fps.text = "FPS %d   (F3 hide, ~ console)" % Engine.get_frames_per_second()
	# One label per panel, changed only when its text changed: laying out the
	# whole overlay's text again 5 times a second made the game stutter while
	# it was open (BUGS B-028).
	for panel: Dictionary in _panels:
		var lines_fn: Callable = panel["lines"]
		var label: Label = panel["label"]
		if not lines_fn.is_valid():
			label.visible = false
			continue
		var lines: PackedStringArray = lines_fn.call()
		var text: String = "== %s ==\n%s" % [panel["title"], "\n".join(lines)]
		if label.text != text:
			label.text = text


func _add_label(label: Label) -> void:
	label.add_theme_font_size_override("font_size", 13)
	_box.add_child(label)
