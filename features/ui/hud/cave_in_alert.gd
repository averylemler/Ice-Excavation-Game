class_name CaveInAlert
extends CenterContainer
## The cave-in warning near the top of the screen (Avery: more time to put a
## beam up): from the first creak until the roof falls or a beam holds it, it
## says what to do and shows how much time is left. Turns to "stay back" once
## the player is clear of the spot. READ-ONLY: listens to CaveInService.

const CLEAR_COLOR: Color = Color(0.55, 0.9, 0.65)
## Extra metres past the rubble before the player counts as clear.
const CLEAR_MARGIN: float = 1.0

var _service: CaveInService = null
var _player: PlayerController = null
## Spot (world) -> seconds until its roof falls.
var _spots: Dictionary[Vector3, float] = {}
var _card: PanelContainer = null
var _title: Label = null
var _advice: Label = null
var _bar: ProgressBar = ProgressBar.new()
var _fill: StyleBoxFlat = StyleBoxFlat.new()


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	offset_top = 130.0
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style: UiStyleConfig = UiStyle.config()
	_card = UiStyle.card(16)
	add_child(_card)
	var box: VBoxContainer = VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card.add_child(box)
	_title = UiStyle.new_label("", style.pack_warning_size, style.warning, true)
	_advice = UiStyle.new_label("", style.message_size, style.cream)
	for label: Label in [_title, _advice]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		box.add_child(label)
	_bar.custom_minimum_size = Vector2(420, 14)
	_bar.show_percentage = false
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fill.set_corner_radius_all(6)
	_bar.add_theme_stylebox_override("fill", _fill)
	box.add_child(_bar)
	visible = false


## Follows this service.
func bind(service: CaveInService) -> void:
	_service = service
	service.warned.connect(func(_peer: int, spot: Vector3) -> void:
		_spots[spot] = service.config.warning_seconds)
	service.settled.connect(func(spot: Vector3, _braced: bool) -> void: _spots.erase(spot))
	service.falling.connect(func(spot: Vector3, _trapped: PackedInt32Array) -> void: _spots.erase(spot))
	service.pit_reset.connect(func() -> void: _spots.clear())


## The local player.
func set_player(player: PlayerController) -> void:
	_player = player


## Heading and advice shown now, "" while there is no warning (tests).
func text() -> String:
	return "%s %s" % [_title.text, _advice.text] if visible else ""


func _process(delta: float) -> void:
	for spot: Vector3 in _spots.keys():
		_spots[spot] = maxf(_spots[spot] - delta, 0.0)
	var near: Vector3 = _nearest()
	visible = near != Vector3.INF
	if visible:
		_show(near)


# The creaking spot nearest the player, or Vector3.INF if none is close.
func _nearest() -> Vector3:
	var best: Vector3 = Vector3.INF
	if not is_instance_valid(_player):
		return best
	var reach: float = _service.config.shake_radius
	for spot: Vector3 in _spots:
		var d: float = _player.global_position.distance_to(spot)
		if d < reach:
			reach = d
			best = spot
	return best


func _show(spot: Vector3) -> void:
	var config: CaveInConfig = _service.config
	var style: UiStyleConfig = UiStyle.config()
	var left: float = _spots[spot]
	_bar.max_value = config.warning_seconds
	_bar.value = left
	_card.modulate.a = 1.0
	if _player.global_position.distance_to(spot) > config.rubble_radius + CLEAR_MARGIN:
		_title.text = "You're clear of the falling ice"
		_advice.text = "Stay back until it has come down."
		_title.add_theme_color_override("font_color", CLEAR_COLOR)
		_fill.bg_color = CLEAR_COLOR
		return
	var urgent: bool = left <= config.warning_seconds * config.urgent_share
	_title.text = "THE ROOF IS COMING DOWN!" if urgent else "The ice above you is cracking!"
	_advice.text = _what_to_do()
	_title.add_theme_color_override("font_color", style.warning)
	_fill.bg_color = style.warning
	if urgent:
		_card.modulate.a = 0.75 + 0.25 * sin(left * 14.0)


func _what_to_do() -> String:
	if _service.player_beam_count() < _service.beam_limit():
		return "Put up a support beam (%s, then %s to fill it with ice), or move away." % [
			UiStyle.key_name(InputActions.BUILD_MENU), UiStyle.key_name(InputActions.INTERACT)]
	if _service.beam_limit() > 0:
		return "Move away! All your support beams are in use."
	return "Move away! Support beams from the shop hold a roof up."
