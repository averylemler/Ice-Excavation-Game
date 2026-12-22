class_name WarmthBar
extends Control
## The warmth meter and a frosty edge on the screen when the player is cold.
## Shown only while warmth is below full. The meter is its own card (`card`),
## which the level hands to Hud.add_corner_card so it always sits above the
## control tips. READ-ONLY: listens to ColdMeter.warmth_changed.

const WARM: Color = Color(1.0, 0.6, 0.25)
const COLD: Color = Color(0.45, 0.75, 1.0)
const FROST: Color = Color(0.8, 0.92, 1.0)
## Strongest frost (alpha) at zero warmth.
const MAX_FROST: float = 0.45

## The meter: a card for the HUD's bottom left corner.
var card: PanelContainer = null

var _bar: ProgressBar = ProgressBar.new()
var _label: Label = Label.new()
var _frost: TextureRect = TextureRect.new()
var _fill: StyleBoxFlat = StyleBoxFlat.new()


func _init() -> void:
	card = UiStyle.card(10)
	card.name = "WarmthCard"
	card.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var gradient: Gradient = Gradient.new()
	gradient.set_color(0, Color(FROST, 0.0))
	gradient.set_color(1, FROST)
	gradient.set_offset(0, 0.55)
	var tex: GradientTexture2D = GradientTexture2D.new()
	tex.gradient = gradient
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 1.0)
	_frost.texture = tex
	_frost.stretch_mode = TextureRect.STRETCH_SCALE
	_frost.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_frost.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_frost.modulate.a = 0.0
	add_child(_frost)
	var box: VBoxContainer = VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(box)
	_label.text = "Warmth"
	_label.add_theme_font_size_override("font_size", 18)
	box.add_child(_label)
	_bar.custom_minimum_size = Vector2(220, 16)
	_bar.show_percentage = false
	_bar.add_theme_stylebox_override("fill", _fill)
	box.add_child(_bar)
	visible = false
	card.visible = false


## Follows this meter.
func bind(meter: ColdMeter) -> void:
	meter.warmth_changed.connect(_on_warmth_changed)


func _on_warmth_changed(warmth: float, max_warmth: float, chill: float) -> void:
	visible = warmth < max_warmth - 0.01
	card.visible = visible
	_bar.max_value = max_warmth
	_bar.value = warmth
	_fill.bg_color = COLD.lerp(WARM, warmth / maxf(max_warmth, 1.0))
	_label.text = "Warmth" if chill <= 0.0 else "Cold! Head up to warm up"
	_frost.modulate.a = chill * MAX_FROST
