class_name TechNodeCard
extends Button
## One upgrade card in the tech tree: name, then its price or what it waits
## for, coloured by state (owned / can buy / short of money / locked), with
## the category's colour as a strip on the left.
## READ-ONLY: shows what it is given; pressing it only selects it (ShopPanel buys).

enum State { OWNED, READY, SHORT, LOCKED }

## The upgrade on this card.
var definition: UpgradeDefinition = null
## The card's state, set by setup().
var state: State = State.LOCKED

var _name: Label = Label.new()
var _status: Label = Label.new()


## Fills the card. `status` is the second line ("$1,200", "Owned", "Needs Ice Pick").
func setup(def: UpgradeDefinition, card_state: State, status: String, accent: Color, config: TechTreeConfig) -> void:
	definition = def
	state = card_state
	custom_minimum_size = config.card_size
	size = config.card_size
	toggle_mode = true
	focus_mode = Control.FOCUS_NONE
	clip_contents = true
	tooltip_text = def.description
	var fill: Color = {State.OWNED: config.owned_fill, State.READY: config.ready_fill,
			State.SHORT: config.short_fill, State.LOCKED: config.locked_fill}[card_state]
	var border: Color = accent if card_state != State.LOCKED else accent.darkened(0.55)
	add_theme_stylebox_override("normal", _box(fill, border, 2))
	add_theme_stylebox_override("hover", _box(fill.lightened(0.12), border, 2))
	add_theme_stylebox_override("pressed", _box(fill.lightened(0.12), UiStyle.config().cream, 3))
	add_theme_stylebox_override("hover_pressed", _box(fill.lightened(0.18), UiStyle.config().cream, 3))
	var box: VBoxContainer = VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box.offset_left = 16
	box.offset_right = -8
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 2)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var dim: bool = card_state == State.LOCKED
	UiStyle.text(_name, 16, UiStyle.config().muted if dim else UiStyle.config().cream, true, 0)
	_name.text = def.display_name
	_name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	box.add_child(_name)
	var status_color: Color = {State.OWNED: UiStyle.config().green, State.READY: UiStyle.config().white,
			State.SHORT: UiStyle.config().warning, State.LOCKED: UiStyle.config().muted}[card_state]
	UiStyle.text(_status, 13, status_color, false, 0)
	_status.text = status
	_status.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	box.add_child(_status)
	add_child(box)
	var strip: ColorRect = ColorRect.new()
	strip.color = border
	strip.position = Vector2(4, 6)
	strip.size = Vector2(5, config.card_size.y - 12)
	strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(strip)


func _box(fill: Color, border: Color, width: int) -> StyleBoxFlat:
	var box: StyleBoxFlat = UiStyle.panel_box(fill, border, 0)
	box.set_border_width_all(width)
	box.set_corner_radius_all(10)
	return box
