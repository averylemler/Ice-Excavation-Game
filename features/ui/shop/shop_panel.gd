class_name ShopPanel
extends CanvasLayer
## The upgrade shop screen, opened from the shop table. Lists upgrades with
## their cost; Buy calls UpgradeService.request_buy(). READ-ONLY otherwise.

## Emitted when the shop opens or closes (the level pauses player input).
signal toggled(is_open: bool)

var _panel: PanelContainer = PanelContainer.new()
var _list: VBoxContainer = VBoxContainer.new()
var _money: Label = Label.new()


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
	_refresh()
	_panel.visible = true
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
	_money.text = "Team money: $%d" % GameSession.economy.get_money()
	for child: Node in _list.get_children():
		child.queue_free()
	for def: UpgradeDefinition in GameSession.upgrades.get_all_definitions():
		var row: HBoxContainer = HBoxContainer.new()
		var info: Label = Label.new()
		info.text = "%s  ($%d)\n%s" % [def.display_name, def.cost, def.description]
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(info)
		var buy: Button = Button.new()
		var owned: bool = GameSession.upgrades.is_owned(def.id)
		var locked: bool = def.requires != &"" and not GameSession.upgrades.is_owned(def.requires)
		buy.text = "Owned" if owned else ("Locked" if locked else "Buy")
		buy.disabled = owned or locked or GameSession.economy.get_money() < def.cost
		if locked:
			info.text += "\n(buy %s first)" % GameSession.upgrades.get_display_name(def.requires)
		buy.custom_minimum_size = Vector2(90, 40)
		var id: StringName = def.id
		buy.pressed.connect(func() -> void: GameSession.upgrades.request_buy(id))
		row.add_child(buy)
		_list.add_child(row)


func _build() -> void:
	_panel.set_anchors_preset(Control.PRESET_CENTER)
	_panel.custom_minimum_size = Vector2(560, 320)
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
	title.add_theme_font_size_override("font_size", 28)
	box.add_child(title)
	box.add_child(_money)
	box.add_child(_list)
	var close_btn: Button = Button.new()
	close_btn.text = "Close (E / Esc)"
	close_btn.pressed.connect(close)
	box.add_child(close_btn)
	_panel.add_child(box)
	add_child(_panel)
