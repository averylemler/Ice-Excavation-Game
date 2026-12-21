class_name ShopPanel
extends CanvasLayer
## The upgrade shop screen, opened from the shop table: a tech tree (Avery:
## "upgrades in the form of a tech tree instead of a list"). Categories down
## the left (data/tech_tree/tech_tree_config.tres), the picked category's tree
## in the middle (TechTreeView), the picked upgrade and its Buy button on the
## right (TechDetailPanel). READ-ONLY: Buy calls UpgradeService.request_buy().

## Emitted when the shop opens or closes (the level pauses player input).
signal toggled(is_open: bool)

var _panel: PanelContainer = PanelContainer.new()
var _money: Label = Label.new()
var _categories: VBoxContainer = VBoxContainer.new()
var _category_group: ButtonGroup = ButtonGroup.new()
var _title: Label = Label.new()
var _blurb: Label = Label.new()
var _scroll: ScrollContainer = ScrollContainer.new()
var _tree: TechTreeView = TechTreeView.new()
var _detail: TechDetailPanel = TechDetailPanel.new()
var _category_id: StringName = &""
var _selected_id: StringName = &""


func _ready() -> void:
	layer = 20
	_build()
	_panel.visible = false
	_tree.card_selected.connect(func(def: UpgradeDefinition) -> void:
		_selected_id = def.id
		_detail.show_upgrade(def))


## Connects to services. Called by the level.
func bind_services() -> void:
	GameSession.economy.money_changed.connect(func(_t: int, _d: int, _r: StringName) -> void: _refresh())
	GameSession.upgrades.upgrade_purchased.connect(func(_id: StringName) -> void: _refresh())
	GameSession.upgrades.upgrade_revoked.connect(func(_id: StringName) -> void: _refresh())  # a tool sold back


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


## Shows category `category_id` (a TechCategory id) and picks its first upgrade
## worth buying. Used by the category buttons and by screenshot tools.
func show_category(category_id: StringName) -> void:
	_category_id = category_id
	_selected_id = &""
	_refresh()
	_scroll.scroll_horizontal = 0
	_scroll.scroll_vertical = 0


## Picks upgrade `upgrade_id` (opens its category). Used by screenshot tools.
func select_upgrade(upgrade_id: StringName) -> void:
	var def: UpgradeDefinition = GameSession.upgrades.get_definition(upgrade_id)
	if def != null:
		_category_id = def.category
		_selected_id = upgrade_id
		_refresh()


func _unhandled_input(event: InputEvent) -> void:
	if _panel.visible and (event.is_action_pressed(InputActions.TOGGLE_MOUSE) or event.is_action_pressed(InputActions.INTERACT)):
		close()
		get_viewport().set_input_as_handled()


func _refresh() -> void:
	if not GameSession.is_active() or not _panel.visible:
		return
	var up: UpgradeService = GameSession.upgrades
	_money.text = "Team money: %s" % Format.money(GameSession.economy.get_money())
	var category: TechCategory = _current_category()
	if category == null:
		return
	_category_id = category.id
	_fill_categories()
	_title.text = category.display_name
	_title.add_theme_color_override("font_color", category.color)
	_blurb.text = category.blurb
	_tree.show_category(category, _selected_id)
	var picked: UpgradeDefinition = up.get_definition(_selected_id)
	if picked == null or picked.category != category.id:
		picked = _tree.first_interesting()
		_selected_id = picked.id if picked != null else &""
		var card: TechNodeCard = _tree.get_card(_selected_id)
		if card != null:
			card.button_pressed = true
	_detail.show_upgrade(picked)


func _current_category() -> TechCategory:
	var categories: Array[TechCategory] = GameSession.upgrades.tech_tree.categories
	for category: TechCategory in categories:
		if category.id == _category_id:
			return category
	return categories[0] if not categories.is_empty() else null


# One button per category: its name, how many of its upgrades you own, and a
# dot when one can be bought right now.
func _fill_categories() -> void:
	for child: Node in _categories.get_children():
		_categories.remove_child(child)
		child.queue_free()
	var up: UpgradeService = GameSession.upgrades
	for category: TechCategory in up.tech_tree.categories:
		var defs: Array[UpgradeDefinition] = up.get_category_definitions(category.id)
		var owned: int = 0
		var ready: bool = false
		for def: UpgradeDefinition in defs:
			owned += 1 if up.is_owned(def.id) else 0
			ready = ready or TechTreeView.state_of(def) == TechNodeCard.State.READY
		var button: Button = Button.new()
		button.toggle_mode = true
		button.button_group = _category_group
		button.focus_mode = Control.FOCUS_NONE
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.custom_minimum_size = Vector2(0, 40)
		button.text = "%s%s   %d/%d" % ["• " if ready else "", category.display_name, owned, defs.size()]
		button.add_theme_font_override("font", UiStyle.config().title_font)
		button.add_theme_font_size_override("font_size", 17)
		button.add_theme_color_override("font_color", category.color.lerp(Color.WHITE, 0.25))
		var box: StyleBoxFlat = UiStyle.panel_box(Color(0.08, 0.14, 0.22, 0.9), category.color.darkened(0.45), 10)
		box.border_width_left = 6
		box.set_corner_radius_all(8)
		button.add_theme_stylebox_override("normal", box)
		var on: StyleBoxFlat = box.duplicate() as StyleBoxFlat
		on.bg_color = category.color.darkened(0.65)
		on.border_color = category.color
		button.add_theme_stylebox_override("pressed", on)
		button.add_theme_stylebox_override("hover_pressed", on)
		button.button_pressed = category.id == _category_id
		button.pressed.connect(show_category.bind(category.id))
		_categories.add_child(button)


func _build() -> void:
	_panel.set_anchors_preset(Control.PRESET_CENTER)
	_panel.custom_minimum_size = Vector2(1480, 820)
	_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = Color(0.06, 0.1, 0.16, 0.96)
	style.set_corner_radius_all(8)
	style.set_content_margin_all(16)
	_panel.add_theme_stylebox_override("panel", style)
	var box: VBoxContainer = VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	var top: HBoxContainer = HBoxContainer.new()
	var title: Label = Label.new()
	title.text = "Tech Tree"
	title.theme_type_variation = &"TitleLabel"
	title.add_theme_font_size_override("font_size", 32)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(title)
	UiStyle.text(_money, 22, UiStyle.config().cream, true, 0)
	_money.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(_money)
	box.add_child(top)
	var middle: HBoxContainer = HBoxContainer.new()
	middle.size_flags_vertical = Control.SIZE_EXPAND_FILL
	middle.add_theme_constant_override("separation", 14)
	_categories.custom_minimum_size = Vector2(230, 0)
	_categories.add_theme_constant_override("separation", 6)
	middle.add_child(_categories)
	var center: VBoxContainer = VBoxContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.add_theme_constant_override("separation", 2)
	UiStyle.text(_title, 26, UiStyle.config().cream, true, 0)
	center.add_child(_title)
	UiStyle.text(_blurb, 15, UiStyle.config().muted, false, 0)
	center.add_child(_blurb)
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	var spacer: MarginContainer = MarginContainer.new()
	spacer.add_theme_constant_override("margin_top", 12)
	spacer.add_theme_constant_override("margin_left", 4)
	spacer.add_child(_tree)
	_scroll.add_child(spacer)
	center.add_child(_scroll)
	middle.add_child(center)
	middle.add_child(_detail)
	box.add_child(middle)
	var close_btn: Button = Button.new()
	close_btn.text = "Close (E / Esc)"
	close_btn.pressed.connect(close)
	box.add_child(close_btn)
	_panel.add_child(box)
	add_child(_panel)
