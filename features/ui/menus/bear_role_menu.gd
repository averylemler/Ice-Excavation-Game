class_name BearRoleMenu
extends PanelContainer
## The small job menu that opens when you right-click a bear: one button per
## role (Digger, Hauler, Conveyor operator, Idle, Artist coming later) and
## "Send home". Read-only UI: calls WorkerService.request_* and closes.
## Placeholder look until the UI pass (Avery: UI comes next).

## Emitted when the menu opens or closes (the level pauses walking).
signal toggled(is_open: bool)

var _workers: WorkerService = null
var _index: int = -1
var _title: Label = Label.new()
var _buttons: VBoxContainer = VBoxContainer.new()


func _ready() -> void:
	visible = false
	set_anchors_preset(Control.PRESET_CENTER)
	var box: VBoxContainer = VBoxContainer.new()
	add_child(box)
	_title.add_theme_font_size_override("font_size", 20)
	box.add_child(_title)
	box.add_child(_buttons)


## Connects to the bear workers.
func bind(workers: WorkerService) -> void:
	_workers = workers


## True while the menu is showing.
func is_open() -> bool:
	return visible


## Opens the menu for bear `index`.
func open(index: int) -> void:
	_index = index
	for child: Node in _buttons.get_children():
		child.queue_free()
	var role: int = _workers.bears[index]["role"]
	_title.text = "Bear %d: %s. Give it a job:" % [index + 1, WorkerService.ROLE_NAMES[role]]
	for r: int in [WorkerService.Role.DIGGER, WorkerService.Role.HAULER, WorkerService.Role.OPERATOR,
			WorkerService.Role.IDLE, WorkerService.Role.ARTIST]:
		_add_button(WorkerService.ROLE_NAMES[r], r == WorkerService.Role.ARTIST,
			func() -> void: _workers.request_assign(_index, r))
	_add_button("Send home to Bearville (no more wage)", false, func() -> void: _workers.request_dismiss(_index))
	_add_button("Close", false, func() -> void: pass)
	visible = true
	position = (get_viewport_rect().size - get_combined_minimum_size()) * 0.5
	toggled.emit(true)


## Closes the menu.
func close() -> void:
	if visible:
		visible = false
		toggled.emit(false)


func _add_button(text: String, disabled: bool, action: Callable) -> void:
	var button: Button = Button.new()
	button.text = text
	button.disabled = disabled
	button.pressed.connect(func() -> void:
		action.call()
		close())
	_buttons.add_child(button)


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed(&"ui_cancel"):
		close()
		get_viewport().set_input_as_handled()
