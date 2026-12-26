class_name PitMenu
extends CanvasLayer
## The Tab menu in the open pit: the layers and what is buried in each (names
## show once uncovered), letters received, the expedition, cold cases, the Co-op and Settings tabs. Buttons: get
## unstuck, start a new pit, quit to the title screen.
## READ-ONLY: shows service state, calls request_* or emits signals the level handles.

## Emitted when the menu opens or closes (the level pauses player input).
signal toggled(is_open: bool)
## "Get unstuck" pressed (the level moves the player back to camp).
signal unstuck_requested()
## "Save and quit to the title screen" pressed (the level saves and leaves).
signal quit_to_title_requested()

var _panel: PanelContainer = PanelContainer.new()
var _tabs: TabContainer = TabContainer.new()
var _pit_tab: VBoxContainer = VBoxContainer.new()
var _letters_tab: VBoxContainer = VBoxContainer.new()
var _coop_tab: CoopTab = CoopTab.new()
var _cases_tab: CasesTab = CasesTab.new()
var _expedition_tab: ExpeditionTab = ExpeditionTab.new()
var _settings_tab: SettingsPanel = SettingsPanel.new()
var _confirm_new_pit: bool = false


func _ready() -> void:
	layer = 25
	_build()
	_panel.visible = false


## Connects to services. Called by the level.
func bind_services(coop: CoopService, cases: ColdCaseService, expedition: ExpeditionService) -> void:
	_coop_tab.bind(coop)
	_expedition_tab.bind(expedition)
	GameSession.pit.final_find_claimed.connect(func(_d: SpecimenDefinition, _f: bool) -> void: _refresh())
	_cases_tab.bind(cases, GameSession.collection)
	GameSession.specimen.specimen_freed.connect(func(_d: SpecimenDefinition, _c: float, _b: int) -> void: _refresh())
	GameSession.rumors.letter_delivered.connect(func(_l: RumorLetter) -> void: _refresh())
	GameSession.pit.pit_started.connect(func(_s: int, _fresh: bool) -> void: close())


## Opens the menu (optionally on the Letters or Expedition tab).
func open(letters: bool = false, expedition: bool = false) -> void:
	_panel.visible = true  # visible first, then fill (BUGS B-004)
	_confirm_new_pit = false
	_expedition_tab.reset()
	_refresh()
	_tabs.current_tab = 1 if letters else (_expedition_tab.get_index() if expedition else 0)
	toggled.emit(true)


## Closes the menu.
func close() -> void:
	if not _panel.visible:
		return
	_panel.visible = false
	toggled.emit(false)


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
	_fill_pit()
	_fill_letters()
	_expedition_tab.refresh()
	_cases_tab.refresh()


func _fill_pit() -> void:
	_clear(_pit_tab)
	var pit: PitService = GameSession.pit
	var specs: SpecimenService = GameSession.specimen
	_label(_pit_tab, "The open pit (%s)" % GameSession.pit.size_name(), 24)
	# First, not after the long find list, so it shows without scrolling (BUGS B-027).
	_button(_pit_tab, "Get unstuck (back to camp)", func() -> void:
		unstuck_requested.emit()
		close())
	_label(_pit_tab, "Freed %d of %d finds. Deeper layers need better tools and pay more." % [
		specs.freed_count(), specs.finds.size()], 16)
	for index: int in pit.config.layers.size():
		var layer: PitLayer = pit.config.layers[index]
		var top: float = pit.config.depth() - pit.config.layer_top(index)
		var tool: ToolDefinition = ToolCatalog.get_tier(layer.min_tool_tier)
		_label(_pit_tab, "%d. %s" % [index + 1, layer.display_name], 20)  # layer names in the title font (Avery)
		var harder: String = "" if layer.hardness <= 1.0 else "   ·   %s times harder to dig" % String.num(layer.hardness, 1)
		_label(_pit_tab, "%.0f to %.0f m deep   ·   needs %s   ·   ice worth x%.0f%s" % [
			top, top + layer.thickness, tool.display_name if tool != null else "?", layer.value_multiplier, harder], 16)
		for i: int in pit.layout.size():
			var layer_of_find: int = pit.layout[i]["layer"]
			if layer_of_find != index or i >= specs.finds.size():
				continue
			var def: SpecimenDefinition = specs.finds[i].definition
			var text: String = "      ??? (still buried somewhere in this layer)"
			if specs.is_freed(i):
				text = "      %s: freed, condition %.0f %%" % [def.display_name, specs.condition_of(i)]
			elif specs.is_discovered(i):
				text = "      %s: uncovered %.0f %%" % [def.display_name, specs.finds[i].get_exposure() * 100.0]
			_label(_pit_tab, text, 15)
	if not _confirm_new_pit:
		_button(_pit_tab, "Restart this pit (new ice, finds in new places, same expedition)", _on_new_pit_pressed)
	else:
		_label(_pit_tab, "This pit will be thrown away. Pick the new pit's size:", 16)
		var config: PitConfig = GameSession.pit.config
		for i: int in config.sizes.size():
			if Net.is_online() and i != config.coop_size:
				continue  # co-op games are always Large (Avery)
			_button(_pit_tab, "%s: %s" % [config.sizes[i].display_name, config.sizes[i].blurb], _start_pit.bind(i))
	_button(_pit_tab, "Save and quit to the title screen", func() -> void: quit_to_title_requested.emit())


func _on_new_pit_pressed() -> void:
	_confirm_new_pit = true
	_refresh()


func _start_pit(size: int) -> void:
	_confirm_new_pit = false
	GameSession.pit.request_new_pit(size)


func _fill_letters() -> void:
	_clear(_letters_tab)
	var letters: Array[RumorLetter] = GameSession.rumors.delivered
	if letters.is_empty():
		_label(_letters_tab, "No letters yet.", 16)
	for i: int in range(letters.size() - 1, -1, -1):
		var letter: RumorLetter = letters[i]
		_label(_letters_tab, letter.title, 20)
		_label(_letters_tab, "From: %s" % letter.sender, 14).modulate = Color(1, 1, 1, 0.7)
		_label(_letters_tab, letter.body, 16)
		_letters_tab.add_child(HSeparator.new())


func _label(parent: Control, text: String, size: int) -> Label:
	var l: Label = Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", size)
	if size >= 20:  # headings in the title font
		l.theme_type_variation = &"TitleLabel"
	parent.add_child(l)
	return l


func _button(parent: Control, text: String, action: Callable) -> void:
	var b: Button = Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, 40)
	b.pressed.connect(action)
	parent.add_child(b)


func _clear(box: Control) -> void:
	for child: Node in box.get_children():
		box.remove_child(child)
		child.queue_free()


func _build() -> void:
	_panel.set_anchors_preset(Control.PRESET_CENTER)
	_panel.custom_minimum_size = Vector2(760, 540)
	_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = Color(0.05, 0.08, 0.13, 0.96)
	style.set_corner_radius_all(8)
	style.set_content_margin_all(16)
	_panel.add_theme_stylebox_override("panel", style)
	for pair: Array in [["Pit", _pit_tab], ["Letters", _letters_tab]]:
		var scroll: ScrollContainer = ScrollContainer.new()
		scroll.name = pair[0]
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		var box: VBoxContainer = pair[1]
		box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		box.add_theme_constant_override("separation", 8)
		scroll.add_child(box)
		_tabs.add_child(scroll)
	_tabs.add_child(_expedition_tab)
	_tabs.add_child(_cases_tab)
	_tabs.add_child(_coop_tab)
	_settings_tab.name = "Settings"
	_tabs.add_child(_settings_tab)
	var root: VBoxContainer = VBoxContainer.new()
	_tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(_tabs)
	var hint: Label = Label.new()
	hint.text = "Tab or Esc to close"
	hint.modulate = Color(1, 1, 1, 0.6)
	root.add_child(hint)
	_panel.add_child(root)
	add_child(_panel)
