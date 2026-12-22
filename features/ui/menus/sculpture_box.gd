class_name SculptureBox
extends CenterContainer
## The small box a finished sculpture opens (E): sell it, or put it up in
## Bearville. Read-only UI: calls WorkerArtist.request_* only.

## Emitted when the box opens or closes (the level pauses walking).
signal toggled(is_open: bool)

var _artist: WorkerArtist = null
var _id: int = -1
var _title: Label = null
var _sell: Button = Button.new()
var _put_up: Button = Button.new()


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	var style: UiStyleConfig = UiStyle.config()
	var panel: PanelContainer = PanelContainer.new()
	add_child(panel)
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	panel.add_child(column)
	_title = UiStyle.new_label("", 28, style.ice_blue, true)
	column.add_child(_title)
	for button: Button in [_sell, _put_up]:
		button.custom_minimum_size = Vector2(380, 48)
		column.add_child(button)
	_sell.pressed.connect(func() -> void:
		_artist.request_sell(_id)
		close())
	_put_up.pressed.connect(func() -> void:
		_artist.request_put_up(_id)
		close())
	var cancel: Button = Button.new()
	cancel.text = "Leave it here"
	cancel.pressed.connect(close)
	column.add_child(cancel)


## Connects to the artist whose sculptures it shows.
func bind(artist: WorkerArtist) -> void:
	_artist = artist
	artist.sculptures_changed.connect(func() -> void:
		if visible and artist.sculpture(_id).is_empty():
			close())  # a friend sold it


## True while the box is showing.
func is_open() -> bool:
	return visible


## Opens the box on sculpture `id`.
func open(id: int) -> void:
	if _artist.sculpture(id).is_empty():
		return
	_id = id
	var spots: int = GameSession.workers.config.town_sculptures
	_title.text = "%s, %s" % [SculptureModels.name_of(id), IceLoad.layer_name(_artist.sculpture(id)["layer"] as int)]
	_sell.text = "Sell it for %s" % Format.money(_artist.price_of(id))
	_put_up.text = "Put it up in Bearville (%d / %d)" % [_artist.in_town(), spots]
	_put_up.disabled = _artist.in_town() >= spots
	visible = true
	toggled.emit(true)


## Closes the box.
func close() -> void:
	if visible:
		visible = false
		toggled.emit(false)


func _input(event: InputEvent) -> void:
	if visible and (event.is_action_pressed(&"ui_cancel") or event.is_action_pressed(InputActions.TOGGLE_MOUSE)):
		close()
		get_viewport().set_input_as_handled()
