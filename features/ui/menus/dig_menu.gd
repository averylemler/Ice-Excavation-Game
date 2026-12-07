class_name DigMenu
extends CanvasLayer
## The Tab menu: this dig's progress and the "Next dig" button, the list of
## levels (replay finished ones), the compendium of everything found, and the
## Co-op tab (CoopTab).
## READ-ONLY: shows service state and calls ProgressionService.request_start_level().

## Emitted when the menu opens or closes (the level pauses player input).
signal toggled(is_open: bool)
## The player pressed "Get unstuck" (the level moves them back to the start).
signal unstuck_requested()
## The player wants to try the open pit (the level switches scene).
signal pit_mode_requested()

var _panel: PanelContainer = PanelContainer.new()
var _tabs: TabContainer = TabContainer.new()
var _this_dig: VBoxContainer = VBoxContainer.new()
var _levels: VBoxContainer = VBoxContainer.new()
var _compendium: VBoxContainer = VBoxContainer.new()
var _coop_tab: CoopTab = CoopTab.new()


func _ready() -> void:
	layer = 25
	_build()
	_panel.visible = false


## Connects to services. Called by the level.
func bind_services() -> void:
	GameSession.progression.records_changed.connect(_refresh)
	GameSession.progression.level_started.connect(func(_i: int, _d: SpecimenDefinition) -> void: close())
	GameSession.specimen.specimen_freed.connect(func(_d: SpecimenDefinition, _c: float, _b: int) -> void: _refresh())


## Adds the Co-op tab for this CoopService. Called by the level.
func bind_coop(coop: CoopService) -> void:
	_coop_tab.bind(coop)


## Opens the menu.
func open() -> void:
	_panel.visible = true  # must be visible first: _refresh() skips hidden menus (BUGS B-004)
	_refresh()
	toggled.emit(true)


## Closes the menu.
func close() -> void:
	if not _panel.visible:
		return
	_panel.visible = false
	toggled.emit(false)


## The "Next dig" button, or null if there is none right now (used by tests).
func find_next_dig_button() -> Button:
	for child: Node in _this_dig.get_children():
		var b: Button = child as Button
		if b != null and b.text.begins_with("Next dig") and not b.is_queued_for_deletion():
			return b
	return null


## True while open.
func is_open() -> bool:
	return _panel.visible


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(InputActions.DIG_MENU):
		if _panel.visible:
			close()
		else:
			open()
		get_viewport().set_input_as_handled()
	elif _panel.visible and event.is_action_pressed(InputActions.TOGGLE_MOUSE):
		close()
		get_viewport().set_input_as_handled()


func _refresh() -> void:
	if not GameSession.is_active() or not _panel.visible:
		return
	_fill_this_dig()
	_fill_levels()
	_fill_compendium()


func _fill_this_dig() -> void:
	_clear(_this_dig)
	var prog: ProgressionService = GameSession.progression
	var def: SpecimenDefinition = prog.current_definition()
	var spec: SpecimenService = GameSession.specimen
	_label(_this_dig, "Level %d of %d: %s" % [prog.current_index + 1, prog.get_level_count(), def.display_name], 24)
	_label(_this_dig, "Uncovered %.0f %%   Condition %.0f %%   Ice sells for $%.2f / L" % [
		spec.get_exposure_percent(), spec.condition, GameSession.economy.get_price_per_litre()], 16)
	if spec.freed:
		_label(_this_dig, "Freed! You can keep mining the leftover ice for cash.", 16)
	else:
		_label(_this_dig, "Uncover %.0f %% of it to free it." % (def.freed_threshold * 100.0), 16)
	var next: int = prog.next_index()
	if next >= 0:
		_button(_this_dig, "Next dig: %s  >" % prog.get_definition(next).display_name, prog.request_start_level.bind(next))
	elif prog.current_index + 1 >= prog.get_level_count():
		_label(_this_dig, "This is the last find for now.", 14)
	else:
		_label(_this_dig, "Free it to unlock the next dig.", 14)
	_button(_this_dig, "Get unstuck (back to the start)", _on_unstuck_pressed)
	_button(_this_dig, "Try the open pit (prototype)  >", func() -> void: pit_mode_requested.emit())


func _on_unstuck_pressed() -> void:
	unstuck_requested.emit()
	close()


func _fill_levels() -> void:
	_clear(_levels)
	var prog: ProgressionService = GameSession.progression
	for i: int in prog.get_level_count():
		var def: SpecimenDefinition = prog.get_definition(i)
		var row: HBoxContainer = HBoxContainer.new()
		var info: Label = Label.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var record: Dictionary = prog.get_record(def.id)
		if not prog.is_unlocked(i):
			info.text = "%d. ???   (locked)" % (i + 1)
		elif record.is_empty():
			info.text = "%d. %s" % [i + 1, def.display_name]
		else:
			var best: float = record.get("best_condition", 0.0)
			info.text = "%d. %s   freed, best condition %.0f %%" % [i + 1, def.display_name, best]
		row.add_child(info)
		if i == prog.current_index:
			var here: Label = Label.new()
			here.text = "digging now"
			row.add_child(here)
		elif prog.is_unlocked(i):
			var b: Button = Button.new()
			b.text = "Replay" if not record.is_empty() else "Play"
			b.pressed.connect(prog.request_start_level.bind(i))
			row.add_child(b)
		_levels.add_child(row)


func _fill_compendium() -> void:
	_clear(_compendium)
	var prog: ProgressionService = GameSession.progression
	var found: int = 0
	for i: int in prog.get_level_count():
		var def: SpecimenDefinition = prog.get_definition(i)
		var record: Dictionary = prog.get_record(def.id)
		var entry: Label = Label.new()
		entry.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		if record.is_empty():
			entry.text = "???  (%s)\nStill frozen somewhere..." % def.category
			entry.modulate = Color(1, 1, 1, 0.5)
		else:
			found += 1
			var best: float = record.get("best_condition", 0.0)
			var times: int = record.get("times_freed", 0)
			entry.text = "%s  (%s)\n%s\nBest condition %.0f %%, freed %d time(s), first on %s" % [
				def.display_name, def.category, def.description, best, times, record.get("first_freed", "?")]
		_compendium.add_child(entry)
		_compendium.add_child(HSeparator.new())
	_compendium.move_child(_label(_compendium, "Found %d of %d" % [found, prog.get_level_count()], 18), 0)


func _label(parent: Control, text: String, size: int) -> Label:
	var l: Label = Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", size)
	parent.add_child(l)
	return l


func _button(parent: Control, text: String, action: Callable) -> void:
	var b: Button = Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, 44)
	b.pressed.connect(action)
	parent.add_child(b)


func _clear(box: Control) -> void:
	for child: Node in box.get_children():
		box.remove_child(child)
		child.queue_free()


func _build() -> void:
	_panel.set_anchors_preset(Control.PRESET_CENTER)
	_panel.custom_minimum_size = Vector2(720, 480)
	_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = Color(0.05, 0.08, 0.13, 0.96)
	style.set_corner_radius_all(8)
	style.set_content_margin_all(16)
	_panel.add_theme_stylebox_override("panel", style)
	for pair: Array in [["This dig", _this_dig], ["Levels", _levels], ["Compendium", _compendium]]:
		var scroll: ScrollContainer = ScrollContainer.new()
		scroll.name = pair[0]
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		var box: VBoxContainer = pair[1]
		box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		box.add_theme_constant_override("separation", 10)
		scroll.add_child(box)
		_tabs.add_child(scroll)
	_tabs.add_child(_coop_tab)
	var root: VBoxContainer = VBoxContainer.new()
	_tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(_tabs)
	var hint: Label = Label.new()
	hint.text = "Tab or Esc to close"
	hint.modulate = Color(1, 1, 1, 0.6)
	root.add_child(hint)
	_panel.add_child(root)
	add_child(_panel)
