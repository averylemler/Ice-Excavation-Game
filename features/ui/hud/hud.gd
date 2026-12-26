class_name Hud
extends CanvasLayer
## On-screen HUD (Avery's UI pass): the stats card (money, pack, the find
## you are uncovering), crosshair, the interaction prompt with keycap badges,
## short messages, the flashing pack full warning, the "Freed!" banner, the tool hotbar, hints that change
## with what you are doing (bottom left) and the F1 card with every control.
## Fonts and colours come from UiStyle.
## READ-ONLY: listens to service signals, never changes state.

const MESSAGE_SECONDS: float = 2.5
const BANNER_SECONDS: float = 6.0
const PACK_WARNING_TEXT: String = "PACK FULL! Ice isn't being collected"

var _stats: StatsCard = StatsCard.new()
var _prompt: PromptView = PromptView.new()
var _message: Label = Label.new()
var _banner: Label = Label.new()
var _message_tween: Tween = null
var _pack_warning: Label = Label.new()
var _pack_warning_tween: Tween = null
var _tool_bar: ToolBar = ToolBar.new()
var _hints: ContextHints = ContextHints.new()
var _hint_card: PanelContainer = null
var _corner: VBoxContainer = VBoxContainer.new()  # bottom left: warnings on top, tips below
var _right: VBoxContainer = VBoxContainer.new()  # top right: stats card, first-time hints below
var _controls: PanelContainer = PanelContainer.new()


func _ready() -> void:
	layer = 10
	_build()


## Connects to the live services. Called by the level once they exist.
func bind_services() -> void:
	GameSession.economy.money_changed.connect(func(total: int, _d: int, _r: StringName) -> void: _set_money(total))
	GameSession.inventory.pack_changed.connect(_on_pack_changed)
	GameSession.inventory.pack_full_warning.connect(_on_pack_full_warning)
	GameSession.specimen.exposure_changed.connect(func(_p: float) -> void: _refresh_find())
	GameSession.specimen.condition_changed.connect(func(_p: float) -> void: _refresh_find())
	GameSession.specimen.focus_changed.connect(func(_i: int) -> void: _refresh_find())
	GameSession.specimen.find_discovered.connect(func(def: SpecimenDefinition) -> void:
		show_message("You hit something frozen in the ice: %s!" % def.display_name))
	GameSession.specimen.specimen_freed.connect(_on_freed)
	GameSession.upgrades.stats_changed.connect(_refresh_pack)
	GameSettings.current().changed.connect(_on_settings_changed)  # lbs / kg, control tips
	Net.notification_received.connect(show_message)
	_hint_card.visible = GameSettings.current().control_tips
	_set_money(GameSession.economy.get_money())
	_refresh_pack()
	_refresh_find()


## Connects to the local player's interaction prompt and tools.
func bind_player(player: PlayerController) -> void:
	player.interactor.prompt_changed.connect(_prompt.show_prompt)
	_tool_bar.bind(player.tool_user)


## Sets where the bottom-left hints come from (see ContextHints.set_source).
func set_hint_source(source: Callable) -> void:
	_hints.set_source(source)


## The hints shown now (debug panel, tests).
func shown_hints() -> String:
	return _hints.shown()


## Puts a card (the warmth meter) in the bottom left corner, above the control
## tips, so the two can never cover each other however many tips there are.
func add_corner_card(card: Control) -> void:
	_corner.add_child(card)
	_corner.move_child(card, 0)


## Puts a card (first-time hints) in the top right corner, under the stats card.
func add_right_card(card: Control) -> void:
	_right.add_child(card)


## True while the control tips are on (Settings).
func are_tips_shown() -> bool:
	return _hint_card.visible


## Shows a short message in the middle of the screen.
func show_message(text: String) -> void:
	_message.text = IceWeight.expand(text)  # ice amounts from the host, in this PC's unit
	_message.modulate.a = 1.0
	if _message_tween != null:
		_message_tween.kill()
	_message_tween = create_tween()
	_message_tween.tween_interval(MESSAGE_SECONDS)
	_message_tween.tween_property(_message, "modulate:a", 0.0, 0.5)


## Flashes the pack full warning (a tool hit ice the pack could not take).
## Each new hit restarts the flash, so it keeps flashing while you dig.
func flash_pack_warning() -> void:
	var style: UiStyleConfig = UiStyle.config()
	if _pack_warning_tween != null:
		_pack_warning_tween.kill()
	_pack_warning.modulate.a = 1.0
	_pack_warning_tween = create_tween()
	var blinks: int = maxi(style.pack_warning_blinks, 1)
	var half: float = style.pack_warning_seconds / float(blinks * 2)
	for i: int in blinks:
		_pack_warning_tween.tween_property(_pack_warning, "modulate:a", 0.25, half)
		_pack_warning_tween.tween_property(_pack_warning, "modulate:a", 1.0, half)
	_pack_warning_tween.tween_property(_pack_warning, "modulate:a", 0.0, 0.4)


## True while the pack full warning is on screen (tests, debug).
func is_pack_warning_shown() -> bool:
	return _pack_warning.modulate.a > 0.01


## Shows or hides the card with every control (F1).
func toggle_controls() -> void:
	_controls.visible = not _controls.visible


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(InputActions.SHOW_CONTROLS):
		toggle_controls()
		get_viewport().set_input_as_handled()


func _set_money(total: int) -> void:
	_stats.set_money(Format.money(total))


func _on_pack_changed(peer_id: int, _litres: float, _capacity: float) -> void:
	if peer_id == Net.local_peer_id():
		_refresh_pack()


func _on_pack_full_warning(peer_id: int) -> void:
	if peer_id == Net.local_peer_id():
		flash_pack_warning()


func _on_settings_changed() -> void:
	_hint_card.visible = GameSettings.current().control_tips
	_refresh_pack()


func _refresh_pack() -> void:
	_stats.set_pack(GameSession.inventory.get_litres(Net.local_peer_id()), GameSession.inventory.get_capacity())


func _refresh_find() -> void:
	var find: Specimen = GameSession.specimen.specimen
	if find == null:
		_stats.set_find("", 0.0, 0.0, false)
		return
	_stats.set_find(find.definition.display_name, GameSession.specimen.get_exposure_percent(),
			GameSession.specimen.condition, GameSession.specimen.is_condition_low())


func _on_freed(definition: SpecimenDefinition, condition: float, bonus: int) -> void:
	_banner.text = "%s FREED!\nCondition %.0f %%   The owl curator paid %s\nKeep digging: more finds are buried deeper" % [
		definition.display_name.to_upper(), condition, Format.money(bonus)]
	_banner.visible = true
	get_tree().create_timer(BANNER_SECONDS).timeout.connect(func() -> void: _banner.visible = false)
	_refresh_find()


func _build() -> void:
	var style: UiStyleConfig = UiStyle.config()
	var root: Control = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	_right.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_right.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_right.offset_right = -16.0
	_right.offset_left = -16.0
	_right.offset_top = 16.0
	_right.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_right.add_theme_constant_override("separation", 8)
	_stats.size_flags_horizontal = Control.SIZE_SHRINK_END
	_right.add_child(_stats)
	root.add_child(_right)
	var cross: Label = UiStyle.new_label("+", 22, Color(1, 1, 1, 0.8))
	_center(cross, root, 0.0)
	_center(_prompt, root, 56.0)
	UiStyle.text(_message, style.message_size, style.cream)
	_center(_message, root, 110.0)
	UiStyle.text(_pack_warning, style.pack_warning_size, style.warning, true)
	_pack_warning.text = PACK_WARNING_TEXT
	_pack_warning.modulate.a = 0.0
	_center(_pack_warning, root, -70.0)
	UiStyle.text(_banner, style.banner_size, style.ice_blue, true, 8)
	_banner.add_theme_font_size_override("font_size", style.banner_size)
	_center(_banner, root, -210.0)
	_banner.visible = false
	_corner.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_corner.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_corner.offset_left = 16.0
	_corner.offset_bottom = -16.0
	_corner.offset_top = -16.0
	_corner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_corner.add_theme_constant_override("separation", 8)
	root.add_child(_corner)
	_hint_card = UiStyle.card(10)
	_hint_card.add_theme_stylebox_override("panel", UiStyle.panel_box(Color(style.panel, 0.55), Color(0, 0, 0, 0), 10))
	_hint_card.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_hint_card.add_child(_hints)
	_corner.add_child(_hint_card)
	root.add_child(_tool_bar)
	_build_controls_card(root)


# The F1 card: every control, in the middle of the screen.
func _build_controls_card(root: Control) -> void:
	var style: UiStyleConfig = UiStyle.config()
	var holder: CenterContainer = CenterContainer.new()
	holder.set_anchors_preset(Control.PRESET_FULL_RECT)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(holder)
	_controls.add_theme_stylebox_override("panel", UiStyle.panel_box(Color(style.panel, 0.95), style.panel_border, 20))
	_controls.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(_controls)
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	_controls.add_child(column)
	column.add_child(UiStyle.new_label("Controls", 30, style.cream, true))
	column.add_child(ControlsList.new())
	column.add_child(UiStyle.key_row(UiStyle.key_name(InputActions.SHOW_CONTROLS), "Close", style.small_size, style.muted))
	_controls.visible = false


# A full-width row centred on the screen, `offset` px below the middle.
func _center(control: Control, root: Control, offset: float) -> void:
	var row: CenterContainer = CenterContainer.new()
	row.anchor_left = 0.0
	row.anchor_right = 1.0
	row.anchor_top = 0.5
	row.anchor_bottom = 0.5
	row.offset_top = offset - 40.0
	row.offset_bottom = offset + 40.0
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if control is Label:
		(control as Label).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	row.add_child(control)
	root.add_child(row)
