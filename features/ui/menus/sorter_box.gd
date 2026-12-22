class_name SorterBox
extends CenterContainer
## A Sorter's box (E on it): a row per kind of ice in the pit and a button per
## belt out, so the player picks which belt each kind rides. Also takes the
## ice inside into the pack. Read-only UI: calls LineMachineService.request_* only.

## Emitted when the box opens or closes (the level pauses walking).
signal toggled(is_open: bool)

var _machines: LineMachineService = null
var _conveyor: ConveyorService = null
var _id: int = -1
var _grid: GridContainer = GridContainer.new()
var _take: Button = Button.new()


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	var style: UiStyleConfig = UiStyle.config()
	var panel: PanelContainer = PanelContainer.new()
	add_child(panel)
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	panel.add_child(column)
	column.add_child(UiStyle.new_label("Sorter", 32, style.cream, true))
	column.add_child(UiStyle.new_label("Pick the belt each kind of ice rides. The belts are numbered where they leave the Sorter.",
			style.small_size, style.ice_blue))
	_grid.columns = 1 + LineMachineList.outs(LineMachineList.SORTER)
	_grid.add_theme_constant_override("h_separation", 10)
	_grid.add_theme_constant_override("v_separation", 6)
	column.add_child(_grid)
	var foot: HBoxContainer = HBoxContainer.new()
	foot.alignment = BoxContainer.ALIGNMENT_END
	foot.add_theme_constant_override("separation", 10)
	_take.pressed.connect(func() -> void: _machines.request_take(_id))
	foot.add_child(_take)
	var done: Button = Button.new()
	done.text = "Done"
	done.pressed.connect(close)
	foot.add_child(done)
	column.add_child(foot)


## Connects to the sorters and the belts that leave them.
func bind(machines: LineMachineService, conveyor: ConveyorService) -> void:
	_machines = machines
	_conveyor = conveyor
	machines.machine_changed.connect(func(id: int) -> void:
		if visible and id == _id:
			_show())
	conveyor.line_changed.connect(func() -> void:
		if visible:
			_fill())


## True while the box is showing.
func is_open() -> bool:
	return visible


## Opens the box on sorter `id`.
func open(id: int) -> void:
	if _machines.machine(id).is_empty():
		return
	_id = id
	_fill()
	visible = true
	toggled.emit(true)


## Closes the box.
func close() -> void:
	if visible:
		visible = false
		toggled.emit(false)


func _fill() -> void:
	for child: Node in _grid.get_children():
		_grid.remove_child(child)
		child.queue_free()
	var m: Dictionary = _machines.machine(_id)
	if m.is_empty():
		close()
		return
	var style: UiStyleConfig = UiStyle.config()
	var outs: int = LineMachineList.outs(LineMachineList.SORTER)
	_grid.add_child(Control.new())
	for out: int in outs:
		var line: Dictionary = _conveyor.line_from("%s/%d" % [m["key"], out])
		var goes: String = YardView.sink_name(line["sink"] as String).capitalize() if line["connected"] else "not joined yet"
		var head: Label = UiStyle.new_label("Belt %d\n%s" % [out + 1, goes], style.small_size, LineMachineModels.BELT_COLORS[out])
		head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_grid.add_child(head)
	for layer: int in IceLoad.layer_count():
		var clear: bool = layer >= _machines.config.clear_min_layer
		_grid.add_child(UiStyle.new_label(IceLoad.layer_name(layer) + ("  (turns clear)" if clear else ""), style.text_size,
				style.ice_blue if clear else style.white))
		for out: int in outs:
			var button: Button = Button.new()
			button.name = "Route_%d_%d" % [layer, out]
			button.custom_minimum_size = Vector2(150, 40)
			button.toggle_mode = true
			button.pressed.connect(_pick.bind(layer, out))
			_grid.add_child(button)
	_show()


func _pick(layer: int, out: int) -> void:
	_machines.request_route(_id, layer, out)
	_show()  # picking the belt it already rides must not unpress the button


# Marks each layer's belt and how much ice is inside.
func _show() -> void:
	var m: Dictionary = _machines.machine(_id)
	var routes: PackedInt32Array = m["routes"]
	for layer: int in routes.size():
		for out: int in LineMachineList.outs(LineMachineList.SORTER):
			var button: Button = _grid.get_node_or_null("Route_%d_%d" % [layer, out]) as Button
			if button != null:
				button.set_pressed_no_signal(routes[layer] == out)
				button.text = "Belt %d" % (out + 1) if routes[layer] == out else "-"
	_take.text = "Take its ice (%s)" % IceWeight.text(m["litres"] as float)
	_take.disabled = (m["litres"] as float) <= 0.01


func _input(event: InputEvent) -> void:
	if visible and (event.is_action_pressed(&"ui_cancel") or event.is_action_pressed(InputActions.TOGGLE_MOUSE)):
		close()
		get_viewport().set_input_as_handled()
