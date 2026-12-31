class_name DebugOverlay
extends CanvasLayer
## F3 overlay: one text panel per system. Each system owns its panel by
## providing a `debug_lines() -> PackedStringArray` callable; this file only
## draws them. Switched off in release builds. Must NOT change game state.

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
	# Only while the overlay is open: timing the graphics card costs a little.
	visibility_changed.connect(func() -> void:
		RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), visible))
	if not OS.is_debug_build():
		switch_off()


## Makes the overlay impossible to open (release builds). It stays in the
## level, because other systems still add panels to it (BUGS B-062).
func switch_off() -> void:
	set_process(false)
	set_process_unhandled_input(false)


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
	_fps.text = "FPS %d   (F3 hide, ~ console)\n%s" % [Engine.get_frames_per_second(), _speed_line()]
	# One label per panel, changed only when its text changed: laying out the
	# whole overlay's text again 5 times a second made the game stutter while
	# it was open (BUGS B-033).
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


# Where a frame's time goes, so a screenshot of a slow spot shows which part
# is slow (BUGS B-052 took longer to find without it).
func _speed_line() -> String:
	var view: RID = get_viewport().get_viewport_rid()
	return "graphics card %.1f ms, drawing setup %.1f ms, scripts %.1f ms, physics %.1f ms, draw calls %d" % [
		RenderingServer.viewport_get_measured_render_time_gpu(view),
		RenderingServer.viewport_get_measured_render_time_cpu(view),
		Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0,
		Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0,
		roundi(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))]


func _add_label(label: Label) -> void:
	label.add_theme_font_size_override("font_size", 13)
	_box.add_child(label)
