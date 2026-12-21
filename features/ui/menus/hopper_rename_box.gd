class_name HopperRenameBox
extends CenterContainer
## The small box that renames a hopper (Avery: "click on the hopper name and
## rename it"). Opens from a hopper's name in the bear list or by
## right-clicking the hopper itself. Enter or Save keeps the name, Esc or
## Cancel doesn't; an empty name gives the hopper its number back.
## Read-only UI: calls HopperNames.request_rename only.

## Emitted when the box opens or closes (the level pauses walking).
signal toggled(is_open: bool)

var _hopper: HopperService = null
var _id: int = HopperNames.NO_HOPPER
var _panel: PanelContainer = PanelContainer.new()
var _edit: LineEdit = LineEdit.new()


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP  # no clicks on the list behind it
	visible = false
	var style: UiStyleConfig = UiStyle.config()
	_panel.add_theme_stylebox_override("panel", UiStyle.panel_box(Color(style.panel, 1.0), style.panel_border, 16))  # solid: it opens over the bear list
	add_child(_panel)
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	_panel.add_child(column)
	column.add_child(UiStyle.new_label("Rename hopper", 28, style.green, true))
	_edit.custom_minimum_size = Vector2(360, 0)
	_edit.select_all_on_focus = true
	_edit.text_submitted.connect(func(_text: String) -> void: save())
	column.add_child(_edit)
	var buttons: HBoxContainer = HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_END
	buttons.add_theme_constant_override("separation", 10)
	column.add_child(buttons)
	var cancel: Button = Button.new()
	cancel.text = "Cancel"
	cancel.pressed.connect(close)
	buttons.add_child(cancel)
	var keep: Button = Button.new()
	keep.text = "Save"
	keep.pressed.connect(save)
	buttons.add_child(keep)


## Connects to the hoppers it renames.
func bind(hopper: HopperService) -> void:
	_hopper = hopper
	_edit.max_length = hopper.config.hopper_name_max


## True while the box is showing.
func is_open() -> bool:
	return visible


## Opens the box on hopper `id`, its name selected so typing replaces it.
func open(id: int) -> void:
	if _hopper.index_of(id) < 0:
		return
	_id = id
	_edit.text = _hopper.names.name_of(id)
	_edit.placeholder_text = "Hopper %d" % id
	visible = true
	toggled.emit(true)
	_edit.grab_focus()
	_edit.edit()
	_edit.select_all()


## Asks for the typed name and closes.
func save() -> void:
	if not visible:
		return
	_hopper.names.request_rename(_id, _edit.text)
	close()


## Closes without renaming.
func close() -> void:
	if visible:
		visible = false
		toggled.emit(false)


func _input(event: InputEvent) -> void:
	if visible and (event.is_action_pressed(&"ui_cancel") or event.is_action_pressed(InputActions.TOGGLE_MOUSE)):
		close()
		get_viewport().set_input_as_handled()  # the bear list behind it stays open
