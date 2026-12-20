class_name BearRoster
extends CenterContainer
## The bear list (Avery's UI pass, replaces the small right-click job menu):
## every hired bear in a scrolling list, each with its outfit colour, its job
## and one icon button per job to reassign it, plus "Send home". A Hire
## button at the top with the next bear's price. Opens from the job board (E)
## or by right-clicking a bear (that bear's row is highlighted).
## Read-only UI: calls WorkerService.request_* only.

## Emitted when the list opens or closes (the level pauses walking).
signal toggled(is_open: bool)

## Jobs offered, in button order, with a short line about each.
const JOBS: Array[Array] = [
	[WorkerService.Role.DIGGER, "digger", "Digs its own patch (right-click the ice to pick it)"],
	[WorkerService.Role.HAULER, "hauler", "Carries diggers' ice to the bear shop"],
	[WorkerService.Role.OPERATOR, "operator", "Runs the Block Compactor (more $ a block)"],
	[WorkerService.Role.IDLE, "idle", "Waits at camp"],
	[WorkerService.Role.ARTIST, "artist", "Coming later"],
]

var _workers: WorkerService = null
var _panel: PanelContainer = PanelContainer.new()
var _list: VBoxContainer = VBoxContainer.new()
var _scroll: ScrollContainer = ScrollContainer.new()
var _hire: Button = Button.new()
var _summary: Label = null
var _focus: int = -1


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	var style: UiStyleConfig = UiStyle.config()
	add_child(_panel)
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	_panel.add_child(column)
	var head: HBoxContainer = HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	head.add_child(UiStyle.new_label("Your bears", 32, style.green, true))
	var spacer: Control = Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(spacer)
	_hire.pressed.connect(func() -> void: _workers.request_hire())
	head.add_child(_hire)
	var close_button: Button = Button.new()
	close_button.text = "Close"
	close_button.pressed.connect(close)
	head.add_child(close_button)
	column.add_child(head)
	_summary = UiStyle.new_label("", style.small_size, style.ice_blue)
	column.add_child(_summary)
	column.add_child(_legend())
	_scroll.custom_minimum_size = Vector2(760, 360)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 6)
	_scroll.add_child(_list)
	column.add_child(_scroll)


## Connects to the bear workers.
func bind(workers: WorkerService) -> void:
	_workers = workers
	workers.bears_changed.connect(func() -> void:
		if visible:
			_fill())
	GameSession.economy.money_changed.connect(func(_t: int, _d: int, _r: StringName) -> void:
		if visible:
			_update_hire())


## True while the list is showing.
func is_open() -> bool:
	return visible


## Opens the list; `focus` is the bear to highlight (-1: none).
func open(focus: int = -1) -> void:
	_focus = focus
	_fill()
	visible = true
	toggled.emit(true)
	if focus >= 0:
		(func() -> void:
			if focus < _list.get_child_count():
				_scroll.ensure_control_visible(_list.get_child(focus) as Control)).call_deferred()


## Closes the list.
func close() -> void:
	if visible:
		visible = false
		toggled.emit(false)


## One line per bear "Bear 1: Digger" (tests, debug).
func describe() -> PackedStringArray:
	var lines: PackedStringArray = []
	for i: int in _workers.bears.size():
		var role: int = _workers.bears[i]["role"]
		lines.append("Bear %d: %s" % [i + 1, WorkerService.ROLE_NAMES[role]])
	return lines


func _unhandled_input(event: InputEvent) -> void:
	if visible and (event.is_action_pressed(&"ui_cancel") or event.is_action_pressed(InputActions.TOGGLE_MOUSE)):
		close()
		get_viewport().set_input_as_handled()


func _fill() -> void:
	for child: Node in _list.get_children():
		child.queue_free()
	var style: UiStyleConfig = UiStyle.config()
	if _workers.bears.is_empty():
		_list.add_child(UiStyle.new_label("No bears yet. Hire one from Bearville with the button above.", style.text_size, style.cream))
	for i: int in _workers.bears.size():
		_list.add_child(_row(i))
	_update_hire()


func _update_hire() -> void:
	var cost: int = _workers.next_cost()
	var locked: bool = not _workers.hire_unlocked()
	var needed: int = _workers.config.igloos_needed
	_hire.disabled = locked or GameSession.economy.get_money() < cost
	_hire.text = ("Build %d igloos in Bearville to hire (%d/%d)" % [needed, mini(_workers.igloos_built(), needed), needed]) if locked else "Hire a bear  %s" % Format.money(cost)
	_summary.text = "%d bear%s   ·   wage %s a day each   ·   pick a job icon to change a bear's job" % [
		_workers.bears.size(), "" if _workers.bears.size() == 1 else "s", Format.money(_workers.config.daily_fee)]


func _row(index: int) -> PanelContainer:
	var style: UiStyleConfig = UiStyle.config()
	var bear: Dictionary = _workers.bears[index]
	var role: int = bear["role"]
	var unpaid: bool = bear["unpaid"]
	var outfit: int = bear["outfit"]
	var row: PanelContainer = PanelContainer.new()
	var focused: bool = index == _focus
	row.add_theme_stylebox_override("panel", UiStyle.panel_box(Color(0.12, 0.22, 0.32, 0.9 if focused else 0.6),
			style.green if focused else Color(0, 0, 0, 0), 8))
	var line: HBoxContainer = HBoxContainer.new()
	line.add_theme_constant_override("separation", 10)
	row.add_child(line)
	var swatch: ColorRect = ColorRect.new()
	swatch.color = WorkerView.OUTFITS[outfit % WorkerView.OUTFITS.size()]
	swatch.custom_minimum_size = Vector2(14, 40)
	line.add_child(swatch)
	var name_box: VBoxContainer = VBoxContainer.new()
	name_box.custom_minimum_size = Vector2(170, 0)
	name_box.add_child(UiStyle.new_label("Bear %d" % (index + 1), style.text_size + 2, style.cream, true))
	var status: String = WorkerService.ROLE_NAMES[role] + ("  ·  UNPAID" if unpaid else "")
	name_box.add_child(UiStyle.new_label(status, style.small_size, style.warning if unpaid else style.white))
	line.add_child(name_box)
	for job: Array in JOBS:
		line.add_child(_job_button(index, job, role))
	if role == WorkerService.Role.HAULER:
		var to_hopper: bool = bear.get("to_hopper", false)
		line.add_child(_haul_to_button(index, to_hopper))
	var spacer: Control = Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(spacer)
	var home: Button = Button.new()
	home.text = "Send home"
	home.tooltip_text = "Back to Bearville: no more wage"
	home.icon = UiStyle.icon("home")
	home.expand_icon = true
	home.add_theme_constant_override("icon_max_width", 30)
	home.pressed.connect(func() -> void: _workers.request_dismiss(index))
	line.add_child(home)
	return row


func _job_button(index: int, job: Array, current: int) -> Button:
	var role: int = job[0]
	var icon_name: String = job[1]
	var blurb: String = job[2]
	var button: Button = Button.new()
	button.custom_minimum_size = Vector2(58, 54)
	button.icon = UiStyle.icon("job_" + icon_name)
	button.expand_icon = true
	button.add_theme_constant_override("icon_max_width", 40)
	button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.tooltip_text = "%s: %s" % [WorkerService.ROLE_NAMES[role], blurb]
	button.disabled = role == WorkerService.Role.ARTIST
	if button.icon == null:
		button.text = WorkerService.ROLE_NAMES[role].substr(0, 1)
	if role == current:
		var style: UiStyleConfig = UiStyle.config()
		var on: StyleBoxFlat = UiStyle.panel_box(Color(0.2, 0.42, 0.3, 1.0), style.green, 4)
		button.add_theme_stylebox_override("normal", on)
		button.add_theme_stylebox_override("hover", on)
	button.pressed.connect(func() -> void: _workers.request_assign(index, role))
	return button


# A hauler's drop-off: press to switch between the bear shop and the hopper.
func _haul_to_button(index: int, to_hopper: bool) -> Button:
	var button: Button = Button.new()
	button.custom_minimum_size = Vector2(120, 54)
	button.text = "Ice to:\n%s" % ("Hopper" if to_hopper else "Bear shop")
	button.tooltip_text = "Where this hauler brings the ice it picks up. Press to switch."
	button.pressed.connect(func() -> void: _workers.request_haul_to(index, not to_hopper))
	return button


# Icon key: what each job icon means.
func _legend() -> GridContainer:
	var style: UiStyleConfig = UiStyle.config()
	var legend: GridContainer = GridContainer.new()
	legend.columns = 2
	legend.add_theme_constant_override("h_separation", 24)
	for job: Array in JOBS.slice(0, 4):
		var role: int = job[0]
		var icon_name: String = job[1]
		var item: HBoxContainer = HBoxContainer.new()
		item.add_theme_constant_override("separation", 4)
		item.add_child(UiStyle.icon_rect("job_" + icon_name, 22))
		item.add_child(UiStyle.new_label("%s: %s" % [WorkerService.ROLE_NAMES[role], job[2]], style.small_size - 2, style.white))
		legend.add_child(item)
	return legend
