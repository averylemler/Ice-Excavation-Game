class_name BuildMenu
extends CenterContainer
## The B build menu (Avery's UI pass): one card per thing you can build
## (ladder, support beam, rappel rope, ice compactor, Ice Robot, Hopper,
## conveyor belt, Block Compactor) with its icon, what it does and its quick
## key. Things the team has not bought yet are greyed out. Picking one closes
## the menu and starts placing it: its blueprint follows the mouse until you
## click (BlueprintPlacer), the same for every card (Avery). The entries come from the
## level (it knows which services own what).
## READ-ONLY UI: never changes game state itself.

## Emitted when the menu opens or closes (the level pauses walking).
signal toggled(is_open: bool)

const COLUMNS: int = 6

## Each {"id", "title", "blurb" (String, or Callable -> String for text that
## changes, like the next price), "action": StringName, "owned": Callable -> bool,
## "locked_text"}, or with "pick": Callable instead of an action (called once
## the menu has closed and the mouse is captured again, e.g. the Decor
## sub-menu's cards).
var _entries: Array[Dictionary] = []
## The heading. Set before adding to the tree.
var title: String = "Build"
## True for the B menu; false for a sub-menu that is only opened by code.
var opens_with_key: bool = true
var _panel: PanelContainer = PanelContainer.new()
var _grid: GridContainer = GridContainer.new()


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	add_child(_panel)
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	_panel.add_child(column)
	var style: UiStyleConfig = UiStyle.config()
	var head: HBoxContainer = HBoxContainer.new()
	head.add_child(UiStyle.new_label(title, 32, style.cream, true))
	var spacer: Control = Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(spacer)
	head.add_child(UiStyle.key_row(UiStyle.key_name(InputActions.BUILD_MENU), "Close", style.small_size, style.muted))
	column.add_child(head)
	column.add_child(UiStyle.new_label("Pick something, point where it should go, click, then fill it with ice (E).", style.small_size, style.ice_blue))
	_grid.columns = COLUMNS
	_grid.add_theme_constant_override("h_separation", 10)
	_grid.add_theme_constant_override("v_separation", 10)
	column.add_child(_grid)


## Sets the things that can be built (see `_entries`).
func set_entries(entries: Array[Dictionary]) -> void:
	_entries = entries


## True while the menu is showing.
func is_open() -> bool:
	return visible


## Opens the menu.
func open() -> void:
	_fill()
	visible = true
	toggled.emit(true)


## Closes the menu.
func close() -> void:
	if visible:
		visible = false
		toggled.emit(false)


## Closes the menu and builds entry `index` (if the team owns it).
func pick(index: int) -> void:
	if index < 0 or index >= _entries.size():
		return
	var entry: Dictionary = _entries[index]
	var owned: Callable = entry["owned"]
	if not owned.call():
		return
	close()
	if entry.has("pick"):
		(entry["pick"] as Callable).call_deferred()
		return
	var action: StringName = entry["action"]
	# After the level re-enabled walking and captured the mouse: press the
	# entry's own key action so its placer handles it like the quick key.
	(func() -> void:
		var press: InputEventAction = InputEventAction.new()
		press.action = action
		press.pressed = true
		Input.parse_input_event(press)).call_deferred()


## Titles of the entries and whether each is owned, "Ladder:yes" (tests, debug).
func describe() -> PackedStringArray:
	var lines: PackedStringArray = []
	for entry: Dictionary in _entries:
		var owned: Callable = entry["owned"]
		lines.append("%s:%s" % [entry["title"], "yes" if owned.call() else "no"])
	return lines


func _input(event: InputEvent) -> void:
	if not visible:
		if opens_with_key and event.is_action_pressed(InputActions.BUILD_MENU) and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			open()
			get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed(InputActions.BUILD_MENU) or event.is_action_pressed(&"ui_cancel") \
			or event.is_action_pressed(InputActions.TOGGLE_MOUSE):
		close()
		get_viewport().set_input_as_handled()
		return
	for i: int in mini(InputActions.TOOL_SLOTS.size(), _entries.size()):
		if event.is_action_pressed(InputActions.TOOL_SLOTS[i]):
			pick(i)
			get_viewport().set_input_as_handled()
			return


func _fill() -> void:
	for child: Node in _grid.get_children():
		child.queue_free()
	for i: int in _entries.size():
		_grid.add_child(_card(i))


func _card(index: int) -> Button:
	var entry: Dictionary = _entries[index]
	var owned_check: Callable = entry["owned"]
	var owned: bool = owned_check.call()
	var style: UiStyleConfig = UiStyle.config()
	var card: Button = Button.new()
	card.custom_minimum_size = Vector2(210, 186)
	card.disabled = not owned
	card.focus_mode = Control.FOCUS_NONE
	card.pressed.connect(pick.bind(index))
	var column: VBoxContainer = VBoxContainer.new()
	column.set_anchors_preset(Control.PRESET_FULL_RECT)
	column.offset_left = 10
	column.offset_right = -10
	column.offset_top = 8
	column.offset_bottom = -8
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_theme_constant_override("separation", 3)
	card.add_child(column)
	var id: StringName = entry["id"]
	var title_text: String = entry["title"]
	var blurb_text: String = _text(entry["blurb"]) if owned else entry["locked_text"]
	var icon: TextureRect = UiStyle.icon_rect("build_" + String(id), 60)
	icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	icon.modulate = Color.WHITE if owned else Color(1, 1, 1, 0.35)
	column.add_child(icon)
	var title: Label = UiStyle.new_label("%d  %s" % [index + 1, title_text], style.text_size, style.cream if owned else style.muted, true)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(title)
	var blurb: Label = UiStyle.new_label(blurb_text, style.small_size - 2,
			style.white if owned else style.muted)
	blurb.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	blurb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	blurb.add_theme_constant_override("outline_size", 0)
	column.add_child(blurb)
	var action: StringName = entry.get("action", &"")
	var key: String = UiStyle.key_name(action) if action != &"" else "?"
	if owned and key != "?":
		var quick: HBoxContainer = UiStyle.key_row(key, "quick key", style.small_size - 3, style.muted)
		quick.alignment = BoxContainer.ALIGNMENT_CENTER
		column.add_child(quick)
	return card


# A blurb is a String, or a Callable that makes one (read each time the menu opens).
func _text(blurb: Variant) -> String:
	if blurb is Callable:
		var made: String = (blurb as Callable).call()
		return made
	var text: String = blurb
	return text
