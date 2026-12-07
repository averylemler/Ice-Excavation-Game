class_name Hud
extends CanvasLayer
## On-screen numbers: money, pack meter, specimen exposure and condition,
## crosshair, interaction prompt, short messages and the "Freed!" banner.
## READ-ONLY: listens to service signals, never changes state.

const MESSAGE_SECONDS: float = 2.5
const BANNER_SECONDS: float = 6.0
const CONDITION_COLOR: Color = Color(1.0, 0.85, 0.7)
const LOW_CONDITION_COLOR: Color = Color(1.0, 0.25, 0.2)
const PIT_HELP: String = "WASD move   Mouse look   Left click chip   Wheel / 1-9 tool   E use   L ladder   C compactor   R scan   T tether   Tab pit menu   F3 debug   ~ console"

var _money: Label = Label.new()
var _pack_bar: ProgressBar = ProgressBar.new()
var _pack_label: Label = Label.new()
var _exposure: Label = Label.new()
var _condition: Label = Label.new()
var _prompt: Label = Label.new()
var _message: Label = Label.new()
var _banner: Label = Label.new()
var _message_tween: Tween = null
var _tool_bar: ToolBar = ToolBar.new()
var _help: Label = Label.new()


func _ready() -> void:
	layer = 10
	_build()


## Connects to the live services. Called by the level once they exist.
func bind_services() -> void:
	GameSession.economy.money_changed.connect(func(total: int, _d: int, _r: StringName) -> void: _set_money(total))
	GameSession.inventory.pack_changed.connect(_on_pack_changed)
	GameSession.specimen.exposure_changed.connect(_set_exposure)
	GameSession.specimen.condition_changed.connect(_set_condition)
	GameSession.specimen.focus_changed.connect(func(_i: int) -> void: _refresh_find())
	GameSession.specimen.find_discovered.connect(func(def: SpecimenDefinition) -> void:
		if GameSession.is_pit():
			show_message("You hit something frozen in the ice: %s!" % def.display_name))
	if GameSession.progression != null:
		GameSession.progression.level_started.connect(_on_level_started)
	GameSession.specimen.specimen_freed.connect(_on_freed)
	GameSession.upgrades.stats_changed.connect(_refresh_pack)
	Net.notification_received.connect(show_message)
	_set_money(GameSession.economy.get_money())
	_refresh_pack()
	_refresh_find()
	if GameSession.is_pit():
		_help.text = PIT_HELP


## Connects to the local player's interaction prompt.
func bind_player(player: PlayerController) -> void:
	player.interactor.prompt_changed.connect(func(text: String) -> void: _prompt.text = text)
	_tool_bar.bind(player.tool_user)


## Shows a short message in the middle of the screen.
func show_message(text: String) -> void:
	_message.text = text
	_message.modulate.a = 1.0
	if _message_tween != null:
		_message_tween.kill()
	_message_tween = create_tween()
	_message_tween.tween_interval(MESSAGE_SECONDS)
	_message_tween.tween_property(_message, "modulate:a", 0.0, 0.5)


func _set_money(total: int) -> void:
	_money.text = Format.money(total)


func _on_pack_changed(peer_id: int, _litres: float, _capacity: float) -> void:
	if peer_id == Net.local_peer_id():
		_refresh_pack()


func _refresh_pack() -> void:
	var litres: float = GameSession.inventory.get_litres(Net.local_peer_id())
	var capacity: float = GameSession.inventory.get_capacity()
	_pack_bar.max_value = capacity
	_pack_bar.value = litres
	_pack_label.text = "Pack  %.0f / %.0f L" % [litres, capacity]


func _refresh_find() -> void:
	_set_exposure(GameSession.specimen.get_exposure_percent())
	_set_condition(GameSession.specimen.condition)


func _set_exposure(percent: float) -> void:
	var find: Specimen = GameSession.specimen.specimen
	if find == null:
		_exposure.text = "No find uncovered yet"
		return
	var prefix: String = (find.definition.display_name + "  ") if GameSession.is_pit() else ""
	_exposure.text = "%sUncovered  %.0f %%" % [prefix, percent]


func _set_condition(percent: float) -> void:
	_condition.visible = GameSession.specimen.specimen != null
	_condition.text = "Condition  %.0f %%" % percent
	var low: bool = GameSession.specimen.is_condition_low()
	_condition.add_theme_color_override("font_color", LOW_CONDITION_COLOR if low else CONDITION_COLOR)


func _on_level_started(_index: int, definition: SpecimenDefinition) -> void:
	_banner.visible = false
	_set_exposure(GameSession.specimen.get_exposure_percent())
	_set_condition(GameSession.specimen.condition)
	show_message("New dig: %s" % definition.display_name)


func _on_freed(definition: SpecimenDefinition, condition: float, bonus: int) -> void:
	var after: String = "Keep digging: more finds are buried deeper" if GameSession.is_pit() \
			else "Keep mining for cash, or press Tab for the next dig"
	_banner.text = "%s FREED!\nCondition %.0f %%   Bonus %s\n%s" % [
		definition.display_name, condition, Format.money(bonus), after]
	_banner.visible = true
	get_tree().create_timer(BANNER_SECONDS).timeout.connect(func() -> void: _banner.visible = false)


func _build() -> void:
	var root: Control = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	# Top-right stats column.
	var stats: VBoxContainer = VBoxContainer.new()
	stats.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	stats.position = Vector2(-300, 16)
	stats.custom_minimum_size = Vector2(280, 0)
	root.add_child(stats)
	_style(_money, 34, Color(0.7, 1.0, 0.7))
	stats.add_child(_money)
	_style(_pack_label, 18, Color.WHITE)
	stats.add_child(_pack_label)
	_pack_bar.custom_minimum_size = Vector2(260, 14)
	_pack_bar.show_percentage = false
	stats.add_child(_pack_bar)
	_style(_exposure, 18, Color(0.75, 0.9, 1.0))
	stats.add_child(_exposure)
	_style(_condition, 18, CONDITION_COLOR)
	stats.add_child(_condition)
	# Crosshair, prompt, message, banner in the centre.
	var cross: Label = Label.new()
	_style(cross, 22, Color(1, 1, 1, 0.8))
	cross.text = "+"
	_center(cross, root, Vector2(0, 0))
	_style(_prompt, 20, Color(1, 1, 0.8))
	_center(_prompt, root, Vector2(0, 50))
	_style(_message, 22, Color(1, 0.9, 0.6))
	_center(_message, root, Vector2(0, 90))
	_style(_banner, 48, Color(0.6, 0.95, 1.0))
	_center(_banner, root, Vector2(0, -200))
	_banner.visible = false
	var help: Label = _help
	_style(help, 14, Color(1, 1, 1, 0.6))
	help.text = "WASD move   Mouse look   Left click chip   Wheel / 1-9 switch tool   E use   Tab dig menu   Esc mouse   F3 debug   ~ console"
	help.position = Vector2(16, 16)
	root.add_child(help)
	root.add_child(_tool_bar)


func _style(label: Label, size: int, color: Color) -> void:
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 5)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE


func _center(label: Label, root: Control, offset: Vector2) -> void:
	label.set_anchors_preset(Control.PRESET_CENTER)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.grow_horizontal = Control.GROW_DIRECTION_BOTH
	label.grow_vertical = Control.GROW_DIRECTION_BOTH
	label.position += offset
	root.add_child(label)
