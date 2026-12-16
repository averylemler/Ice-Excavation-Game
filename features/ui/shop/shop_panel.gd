class_name ShopPanel
extends CanvasLayer
## The upgrade shop screen, opened from the shop table. "Shop" tab lists the
## next step of each upgrade line; "Tech tree" tab (TechTreeView) shows every
## step, past and future. Buy calls UpgradeService.request_buy(). READ-ONLY otherwise.

## Emitted when the shop opens or closes (the level pauses player input).
signal toggled(is_open: bool)

var _panel: PanelContainer = PanelContainer.new()
var _list: VBoxContainer = VBoxContainer.new()
var _money: Label = Label.new()
var _tree: TechTreeView = TechTreeView.new()


func _ready() -> void:
	layer = 20
	_build()
	_panel.visible = false


## Connects to services. Called by the level.
func bind_services() -> void:
	GameSession.economy.money_changed.connect(func(_t: int, _d: int, _r: StringName) -> void: _refresh())
	GameSession.upgrades.upgrade_purchased.connect(func(_id: StringName) -> void: _refresh())


## Opens the shop.
func open() -> void:
	_panel.visible = true
	_refresh()
	toggled.emit(true)


## Closes the shop.
func close() -> void:
	_panel.visible = false
	toggled.emit(false)


## True while open.
func is_open() -> bool:
	return _panel.visible


func _unhandled_input(event: InputEvent) -> void:
	if _panel.visible and (event.is_action_pressed(InputActions.TOGGLE_MOUSE) or event.is_action_pressed(InputActions.INTERACT)):
		close()
		get_viewport().set_input_as_handled()


func _refresh() -> void:
	if not GameSession.is_active():
		return
	if not _panel.visible:
		return
	_money.text = "Team money: %s" % Format.money(GameSession.economy.get_money())
	_tree.refresh()
	for child: Node in _list.get_children():
		child.queue_free()
	var owned_names: PackedStringArray = PackedStringArray()
	for def: UpgradeDefinition in GameSession.upgrades.get_all_definitions():
		if GameSession.upgrades.is_owned(def.id):
			owned_names.append(def.display_name)
			continue
		if def.requires != &"" and not GameSession.upgrades.is_owned(def.requires):
			continue  # only the next step of each upgrade line is shown
		var row: HBoxContainer = HBoxContainer.new()
		var text: VBoxContainer = VBoxContainer.new()
		text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		text.add_theme_constant_override("separation", 0)
		var name_label: Label = UiStyle.new_label("%s  (%s)" % [def.display_name, Format.money(def.cost)],
				UiStyle.config().text_size + 2, UiStyle.config().cream, true)  # upgrade names in the title font (Avery)
		name_label.add_theme_constant_override("outline_size", 0)
		text.add_child(name_label)
		var info: Label = Label.new()
		info.text = def.description
		info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		text.add_child(info)
		row.add_child(text)
		var buy: Button = Button.new()
		var deep_enough: bool = GameSession.upgrades.depth_allows(def)
		buy.text = "Buy" if deep_enough else "Dig %.0f m" % def.min_depth
		buy.disabled = GameSession.economy.get_money() < def.cost or not deep_enough
		buy.custom_minimum_size = Vector2(90, 40)
		buy.pressed.connect(GameSession.upgrades.request_buy.bind(def.id))
		row.add_child(buy)
		_list.add_child(row)
	var owned: Label = Label.new()
	owned.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	owned.modulate = Color(1, 1, 1, 0.65)
	owned.text = "Owned: " + (", ".join(owned_names) if not owned_names.is_empty() else "nothing yet")
	_list.add_child(owned)


func _build() -> void:
	_panel.set_anchors_preset(Control.PRESET_CENTER)
	_panel.custom_minimum_size = Vector2(900, 600)
	_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = Color(0.06, 0.1, 0.16, 0.95)
	style.set_corner_radius_all(8)
	style.set_content_margin_all(16)
	_panel.add_theme_stylebox_override("panel", style)
	var box: VBoxContainer = VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	var title: Label = Label.new()
	title.text = "Tool Shop"
	title.theme_type_variation = &"TitleLabel"
	title.add_theme_font_size_override("font_size", 32)
	box.add_child(title)
	box.add_child(_money)
	var tabs: TabContainer = TabContainer.new()
	tabs.custom_minimum_size = Vector2(0, 430)
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.name = "Shop"
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_list)
	tabs.add_child(scroll)
	_tree.name = "Tech tree"
	tabs.add_child(_tree)
	box.add_child(tabs)
	var close_btn: Button = Button.new()
	close_btn.text = "Close (E / Esc)"
	close_btn.pressed.connect(close)
	box.add_child(close_btn)
	_panel.add_child(box)
	add_child(_panel)
