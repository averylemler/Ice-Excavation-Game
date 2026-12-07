class_name LoadingScreen
extends CanvasLayer
## Full-screen "Building the pit" screen: a block of ice that melts as the
## pit gets ready (MeltingBlock), a status line, a thin progress bar and a tip.
## The level calls begin() before it builds a pit, step() between build steps
## (the build runs in one frame, so step() forces a redraw to keep the screen
## alive), then finish_after_meshing() to wait for the ice meshes and fade out.
## READ-ONLY: shows what the level tells it; changes no game state.

## Emitted when the screen opens or closes (the level pauses player input).
signal toggled(is_open: bool)

const CONFIG: LoadingConfig = preload("res://data/ui/loading_config.tres")

var _root: ColorRect = ColorRect.new()
var _title: Label = Label.new()
var _status: Label = Label.new()
var _bar: ProgressBar = ProgressBar.new()
var _block: MeltingBlock = MeltingBlock.new()
var _tip: Label = Label.new()
## Bumped by every begin(), so an older wait can tell it is out of date.
var _run: int = 0
var _fade: Tween = null


func _ready() -> void:
	layer = 90
	_build()
	_root.visible = false


## Shows the screen (or restarts it) with a title such as "Building the pit".
func begin(title: String) -> void:
	_run += 1
	if _fade != null:
		_fade.kill()
		_fade = null
	_root.modulate.a = 1.0
	_title.text = title
	_tip.text = CONFIG.tips[randi() % CONFIG.tips.size()] if not CONFIG.tips.is_empty() else ""
	var was_open: bool = _root.visible
	_root.visible = true
	if not was_open:
		toggled.emit(true)
	step("Starting", 0.0)


## Shows what is being done and how far along (0..1), and redraws at once.
func step(status: String, fraction: float) -> void:
	if not _root.visible:
		return
	_status.text = status
	_set_progress(fraction)
	if DisplayServer.get_name() != "headless" and is_inside_tree():
		RenderingServer.force_draw(true, 0.0)


## Keeps the screen up while `pending` (chunks still meshing) is high: until
## CONFIG.ready_chunks of them are done (or all), or the wait runs out. Fills
## the bar from `from_fraction`, then fades out. Not awaited by the level: it
## runs over the next frames.
func finish_after_meshing(pending: Callable, from_fraction: float) -> void:
	var run: int = _run
	var first: int = pending.call()
	var goal: int = mini(first, CONFIG.ready_chunks)
	var deadline: int = Time.get_ticks_msec() + int(CONFIG.max_wait_seconds * 1000.0)
	while is_inside_tree() and run == _run and Time.get_ticks_msec() < deadline:
		var left: int = pending.call()
		var done: int = first - left
		if left <= 0 or done >= goal:
			break
		_status.text = "Shaping the ice"
		_set_progress(lerpf(from_fraction, 1.0, float(done) / float(goal)))
		await get_tree().process_frame
	if run == _run and is_inside_tree():
		_close()


## True while the screen is up.
func is_open() -> bool:
	return _root.visible


func _set_progress(fraction: float) -> void:
	_bar.value = clampf(fraction, 0.0, 1.0) * 100.0
	_block.melt = fraction


func _close() -> void:
	_status.text = "Ready"
	_set_progress(1.0)
	_fade = create_tween()
	_fade.tween_property(_root, "modulate:a", 0.0, CONFIG.fade_seconds)
	_fade.tween_callback(func() -> void:
		_root.visible = false
		_fade = null
		toggled.emit(false))


# Plain anchored controls, no containers: containers lay out a frame late,
# and step() draws in the middle of a frame.
func _build() -> void:
	_root.color = CONFIG.background
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root)
	_root.add_child(_block)
	_center(_block, -250.0, 220.0)
	_block.offset_left = -130.0
	_block.offset_right = 130.0
	_add_line(_title, 40, -20.0, 56.0)
	_add_line(_status, 20, 40.0, 30.0)
	_status.modulate = Color(0.8, 0.9, 1.0)
	_root.add_child(_bar)
	_center(_bar, 80.0, 8.0)
	_bar.show_percentage = false
	var fill: StyleBoxFlat = StyleBoxFlat.new()
	fill.bg_color = CONFIG.bar_color
	fill.set_corner_radius_all(4)
	_bar.add_theme_stylebox_override("fill", fill)
	var back: StyleBoxFlat = StyleBoxFlat.new()
	back.bg_color = Color(1.0, 1.0, 1.0, 0.12)
	back.set_corner_radius_all(4)
	_bar.add_theme_stylebox_override("background", back)
	_add_line(_tip, 18, 104.0, 60.0)
	_tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tip.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	_tip.modulate = Color(0.75, 0.8, 0.88)


func _add_line(label: Label, font_size: int, top: float, height: float) -> void:
	label.add_theme_font_size_override("font_size", font_size)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_root.add_child(label)
	_center(label, top, height)


# Centred horizontally, 560 px wide, `top` px below the screen's middle.
func _center(control: Control, top: float, height: float) -> void:
	control.anchor_left = 0.5
	control.anchor_right = 0.5
	control.anchor_top = 0.5
	control.anchor_bottom = 0.5
	control.offset_left = -280.0
	control.offset_right = 280.0
	control.offset_top = top
	control.offset_bottom = top + height
