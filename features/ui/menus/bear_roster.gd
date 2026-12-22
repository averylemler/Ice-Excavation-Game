class_name BearRoster
extends CenterContainer
## The bear list (Avery's UI pass, replaces the small right-click job menu):
## every hired bear in a scrolling list, each with its outfit colour, its job
## and one icon button per job to reassign it, plus "Send home". A Hire
## button at the top with the next bear's price. Opens from the job board (E)
## or by right-clicking a bear (that bear's row is highlighted). A hauler's row
## picks where it brings its ice: the bear shop or any hopper (Avery). Under
## the list, every hopper's name: click one to rename it.
## Read-only UI: calls WorkerService.request_* only.

## Emitted when the list opens or closes (the level pauses walking).
signal toggled(is_open: bool)
## A hopper's name was clicked (the level opens the rename box).
signal rename_requested(hopper_id: int)

## Jobs offered, in button order, with a short line about each.
const JOBS: Array[Array] = [
	[WorkerService.Role.DIGGER, "digger", "Digs its own patch (right-click the ice to pick it)"],
	[WorkerService.Role.HAULER, "hauler", "Carries ice to the bear shop, or the hopper you pick"],
	[WorkerService.Role.OPERATOR, "operator", "Runs the Block Compactor (more $ a block)"],
	[WorkerService.Role.IDLE, "idle", "Waits at camp"],
	[WorkerService.Role.ARTIST, "artist", "Carves clear ice into sculptures by an Ice Polisher"],
]

var _workers: WorkerService = null
var _hopper: HopperService = null
var _panel: PanelContainer = PanelContainer.new()
var _list: VBoxContainer = VBoxContainer.new()
var _scroll: ScrollContainer = ScrollContainer.new()
var _hire: Button = Button.new()
var _summary: Label = null
var _focus: int = -1
var _hopper_row: HFlowContainer = HFlowContainer.new()
var _shown: Array = []  # what the rows show now; they are only built again when it changes
var _picking: bool = false  # a drop-off list is open: don't free it under the mouse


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
	_hopper_row.add_theme_constant_override("h_separation", 8)
	column.add_child(_hopper_row)


## Connects to the bear workers and the hoppers haulers can bring ice to.
func bind(workers: WorkerService, hopper: HopperService) -> void:
	_workers = workers
	_hopper = hopper
	for changed: Signal in [hopper.layout_changed, hopper.names.names_changed]:
		changed.connect(func() -> void:
			if visible:
				_fill())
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
	_picking = false
	_shown = []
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
	_update_hire()
	var now: Array = _state()
	if _picking or now == _shown:
		return  # a digger's bite changes the bears too, but nothing the rows show
	_shown = now
	_fill_hoppers()
	for child: Node in _list.get_children():
		child.queue_free()
	var style: UiStyleConfig = UiStyle.config()
	if _workers.bears.is_empty():
		_list.add_child(UiStyle.new_label("No bears yet. Hire one from Bearville with the button above.", style.text_size, style.cream))
	for i: int in _workers.bears.size():
		_list.add_child(_row(i))


# Everything the rows show: each bear's job, pay, outfit and drop-off, and the hoppers' names.
func _state() -> Array:
	var state: Array = [_hopper.hoppers.map(func(h: Dictionary) -> String: return _hopper.names.name_of(h["id"] as int))]
	for i: int in _workers.bears.size():
		var bear: Dictionary = _workers.bears[i]
		state.append([bear["role"], bear["unpaid"], bear["outfit"], _workers.haul_hopper(i)])
	return state


# "Hoppers:" and a button per hopper with its name; press it to rename it.
func _fill_hoppers() -> void:
	for child: Node in _hopper_row.get_children():
		child.queue_free()
	_hopper_row.visible = not _hopper.hoppers.is_empty()
	var style: UiStyleConfig = UiStyle.config()
	_hopper_row.add_child(UiStyle.new_label("Hoppers (click a name to rename it):", style.small_size, style.ice_blue))
	for h: Dictionary in _hopper.hoppers:
		var id: int = h["id"]
		var button: Button = Button.new()
		button.text = _hopper.names.name_of(id)
		button.tooltip_text = "Rename this hopper"
		button.pressed.connect(func() -> void: rename_requested.emit(id))
		_hopper_row.add_child(button)


func _update_hire() -> void:
	var cost: int = _workers.next_cost()
	var locked: bool = not _workers.hire_unlocked()
	var needed: int = _workers.config.igloos_needed
	_hire.disabled = locked or GameSession.economy.get_money() < cost
	_hire.text = ("Build %d igloos in Bearville to hire (%d/%d)" % [needed, mini(_workers.igloos_built(), needed), needed]) if locked else "Hire a bear  %s" % Format.money(cost)
	_summary.text = "%d bear%s   ·   wage %s a day each   ·   pick a job icon to change a bear's job" % [
		_workers.bears.size(), "" if _workers.bears.size() == 1 else "s", Format.money(_workers.wage())]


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
		line.add_child(_haul_to_picker(index))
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
	if role == WorkerService.Role.ARTIST and role != current:
		var why: String = _workers.artist_refusal(index)
		button.disabled = why != ""
		if why != "":
			button.tooltip_text = "Artist: " + why
	if button.icon == null:
		button.text = WorkerService.ROLE_NAMES[role].substr(0, 1)
	if role == current:
		var style: UiStyleConfig = UiStyle.config()
		var on: StyleBoxFlat = UiStyle.panel_box(Color(0.2, 0.42, 0.3, 1.0), style.green, 4)
		button.add_theme_stylebox_override("normal", on)
		button.add_theme_stylebox_override("hover", on)
	button.pressed.connect(func() -> void: _workers.request_assign(index, role))
	return button


# A hauler's drop-off: "Ice to:" and a list of the bear shop and every hopper.
func _haul_to_picker(index: int) -> VBoxContainer:
	var style: UiStyleConfig = UiStyle.config()
	var box: VBoxContainer = VBoxContainer.new()
	box.add_theme_constant_override("separation", 0)
	box.add_child(UiStyle.new_label("Ice to:", style.small_size - 2, style.ice_blue))
	var picker: OptionButton = OptionButton.new()
	picker.name = "HaulTo"
	picker.custom_minimum_size = Vector2(170, 0)
	picker.clip_text = true
	picker.fit_to_longest_item = false
	picker.tooltip_text = "Where this hauler brings ice from diggers and robots"
	picker.add_item("Bear shop", HopperNames.NO_HOPPER)
	for h: Dictionary in _hopper.hoppers:
		var id: int = h["id"]
		picker.add_item(_hopper.names.name_of(id), id)
	picker.select(picker.get_item_index(_workers.haul_hopper(index)))
	picker.item_selected.connect(func(item: int) -> void: _workers.request_haul_to(index, picker.get_item_id(item)))
	picker.get_popup().about_to_popup.connect(func() -> void: _picking = true)
	picker.get_popup().popup_hide.connect(func() -> void:
		_picking = false
		_fill.call_deferred())
	box.add_child(picker)
	return box


# Icon key: what each job icon means.
func _legend() -> GridContainer:
	var style: UiStyleConfig = UiStyle.config()
	var legend: GridContainer = GridContainer.new()
	legend.columns = 2
	legend.add_theme_constant_override("h_separation", 24)
	for job: Array in JOBS:
		var role: int = job[0]
		var icon_name: String = job[1]
		var item: HBoxContainer = HBoxContainer.new()
		item.add_theme_constant_override("separation", 4)
		item.add_child(UiStyle.icon_rect("job_" + icon_name, 22))
		item.add_child(UiStyle.new_label("%s: %s" % [WorkerService.ROLE_NAMES[role], job[2]], style.small_size - 2, style.white))
		legend.add_child(item)
	return legend
