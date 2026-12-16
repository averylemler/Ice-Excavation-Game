class_name PromptView
extends PanelContainer
## The interaction prompt under the crosshair, with each key drawn as a
## keycap badge: [E] Sell your ice  [G] Pick the robot up (Avery's UI pass).
## Prompts are split by PromptParser. Created by Hud. READ-ONLY.

var _row: HBoxContainer = HBoxContainer.new()
var _text: String = ""


func _ready() -> void:
	var style: UiStyleConfig = UiStyle.config()
	add_theme_stylebox_override("panel", UiStyle.panel_box(Color(style.panel, 0.7), Color(0, 0, 0, 0), 10))
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_row.add_theme_constant_override("separation", 18)
	_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_row)
	visible = false


## Shows `prompt` ("" hides it).
func show_prompt(prompt: String) -> void:
	if prompt == _text:
		return
	_text = prompt
	for child: Node in _row.get_children():
		child.queue_free()
	var style: UiStyleConfig = UiStyle.config()
	for part: Dictionary in PromptParser.parse(prompt):
		var key: String = part["key"]
		var text: String = part["text"]
		_row.add_child(UiStyle.key_row(key, text, style.prompt_size, style.cream if key == "" else style.white))
	visible = prompt.strip_edges() != ""


## The prompt being shown (tests).
func current() -> String:
	return _text
