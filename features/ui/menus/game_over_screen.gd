class_name GameOverScreen
extends CanvasLayer
## The game-over card (Avery: if you die the game is over, and you start
## again from the most recent save). The screen fades to a dark red, then
## shows what killed you, a hint, and the way back: alone "Load last save"
## (or "Start over" without a save) and "Quit to the title screen"; in
## co-op "Wake up at camp". Keeps working while the game is paused.
## READ-ONLY: shows what the level tells it and emits which button was
## pressed; the level does the rest.

## "Load last save" (or "Start over") was pressed.
signal load_pressed()
## "Quit to the title screen" was pressed.
signal title_pressed()
## Co-op: "Wake up at camp" was pressed.
signal wake_pressed()

var _root: ColorRect = ColorRect.new()
var _card: PanelContainer = null
var _title: Label = null
var _tip: Label = null
var _buttons: VBoxContainer = VBoxContainer.new()
var _fade: Tween = null


func _ready() -> void:
	layer = 95
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build()
	_root.visible = false


## Goes fully black over `seconds` after `delay`, without the card (buried by
## a cave-in). open() then carries on from black.
func black_out(delay: float, seconds: float) -> void:
	_card.modulate.a = 0.0
	_root.color = Color(0.0, 0.0, 0.0, 0.0)
	_root.visible = true
	if _fade != null:
		_fade.kill()
	_fade = create_tween()
	_fade.tween_interval(delay)
	_fade.tween_property(_root, "color:a", 1.0, seconds)


## Fades in to `color` over `seconds`, then shows the card. alone: offer
## the last save (`has_save`) and the title screen; else waking up at camp.
func open(title: String, tip: String, alone: bool, has_save: bool, color: Color, seconds: float) -> void:
	_title.text = title
	_tip.text = tip
	for child: Node in _buttons.get_children():
		child.queue_free()
	if alone:
		_add_button("Load last save" if has_save else "Start over", load_pressed)
		_add_button("Quit to the title screen", title_pressed)
	else:
		_add_button("Wake up at camp", wake_pressed)
	var dark: float = _root.color.a if _root.visible else 0.0  # already black: stay black
	_root.color = Color(color, dark)
	_card.modulate.a = 0.0
	_root.visible = true
	if _fade != null:
		_fade.kill()
	_fade = create_tween()
	_fade.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_fade.tween_property(_root, "color:a", maxf(color.a, dark), seconds)
	_fade.tween_property(_card, "modulate:a", 1.0, 0.4)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


## Hides the card (co-op, after waking up).
func close() -> void:
	if _fade != null:
		_fade.kill()
		_fade = null
	_root.visible = false


## True while the card is up.
func is_open() -> bool:
	return _root.visible


## Button labels shown right now (tests).
func button_texts() -> PackedStringArray:
	var texts: PackedStringArray = []
	for child: Node in _buttons.get_children():
		var button: Button = child as Button
		if button != null and not button.is_queued_for_deletion():
			texts.append(button.text)
	return texts


func _add_button(text: String, pressed: Signal) -> void:
	var button: Button = Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(320, 52)
	button.add_theme_font_override("font", UiStyle.config().title_font)
	button.add_theme_font_size_override("font_size", 24)
	button.pressed.connect(func() -> void: pressed.emit())
	_buttons.add_child(button)


func _build() -> void:
	var style: UiStyleConfig = UiStyle.config()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root)
	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(center)
	_card = UiStyle.card(28)
	_card.mouse_filter = Control.MOUSE_FILTER_PASS
	_card.custom_minimum_size = Vector2(620, 0)
	center.add_child(_card)
	var box: VBoxContainer = VBoxContainer.new()
	box.add_theme_constant_override("separation", 16)
	_card.add_child(box)
	box.add_child(UiStyle.new_label("GAME OVER", 22, style.warning, true))
	_title = UiStyle.new_label("", style.banner_size, style.cream, true)
	_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_title)
	_tip = UiStyle.new_label("", style.text_size, style.white)
	_tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_tip)
	_buttons.add_theme_constant_override("separation", 10)
	_buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_child(_buttons)
	for label: Label in [box.get_child(0) as Label, _title, _tip]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
