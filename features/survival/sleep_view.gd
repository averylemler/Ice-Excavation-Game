class_name SleepView
extends CanvasLayer
## Going to sleep, as the local player sees it: E on the sleeping bag fades
## the screen dark, then asks SleepService to sleep. In co-op you lie there
## ("Waiting for the others to get in bed, 1 of 2", E to get up) until
## everyone is in. When the night is slept away the screen stays dark a
## moment, shows the new day and fades back in. While it is up the level
## turns player input off (toggled). READ-ONLY: calls request_sleep(), shows
## what SleepService says.

## Emitted when the sleep screen comes up or goes away (the level pauses input).
signal toggled(is_open: bool)
## A short message for the HUD.
signal message(text: String)
## The local player woke up on a new morning (the level warms them up).
signal woke(day: int)

## Seconds to wait for the host's answer before getting up again.
const ASK_TIMEOUT: float = 3.0

var _service: SleepService = null
var _config: SurvivalConfig = null
var _root: ColorRect = ColorRect.new()
var _label: Label = Label.new()
var _hint: Label = Label.new()
## Faded to dark and asking to sleep (before the host's answer).
var _settling: bool = false
var _asked: bool = false
## Seconds since asking (a refused ask gets no answer: give up after a while).
var _asked_for: float = 0.0
## Seconds of morning left: dark, then fading in.
var _morning_left: float = 0.0
var _open: bool = false


func _ready() -> void:
	layer = 80
	_build()


## Follows `service`; `bag` is the sleeping bag E is pressed on.
func bind(service: SleepService, bag: SleepingBag, config: SurvivalConfig) -> void:
	_service = service
	_config = config
	bag.interacted.connect(_on_bag_used)
	service.sleepers_changed.connect(_on_sleepers_changed)
	service.slept.connect(_on_slept)


## True while the sleep screen is up (input is off).
func is_open() -> bool:
	return _open


## Gets into the bag as if E was pressed on it (cheat `sleep`, tests).
func sleep_now() -> void:
	_on_bag_used()


func _process(delta: float) -> void:
	if _service == null:
		return
	var asleep: bool = _service.is_asleep()
	var target: float = 0.0
	if _morning_left > 0.0:
		_morning_left -= delta
		target = 1.0 if _morning_left > _config.fade_seconds else 0.0
	elif _settling or asleep:
		target = 1.0 if _settling or _service.sleepers.size() >= _service.player_count() else _config.waiting_darkness
	var step: float = delta / maxf(_config.fade_seconds, 0.01)
	_root.color.a = move_toward(_root.color.a, target, step)
	if _settling and not _asked and _root.color.a >= 0.99:
		_asked = true
		_asked_for = 0.0
		_service.request_sleep(true)
	elif _settling and _asked:
		_asked_for += delta
		_settling = _asked_for < ASK_TIMEOUT
	if asleep and not _settling:
		var count: int = _service.sleepers.size()
		_label.text = "Sleeping..." if count >= _service.player_count() \
				else "Waiting for the others to get in bed (%d of %d)" % [count, _service.player_count()]
		_hint.text = "Press %s to get up" % UiStyle.key_name(InputActions.INTERACT)
	_label.modulate.a = _root.color.a
	_hint.modulate.a = _root.color.a if asleep and _service.player_count() > 1 else 0.0
	_set_open(_settling or asleep or _morning_left > 0.0 or _root.color.a > 0.05)


func _unhandled_input(event: InputEvent) -> void:
	if _service != null and _service.is_asleep() and _morning_left <= 0.0 \
			and event.is_action_pressed(InputActions.INTERACT):
		_service.request_sleep(false)
		get_viewport().set_input_as_handled()


func _on_bag_used() -> void:
	if _settling or _service.is_asleep():
		return
	if not _service.can_sleep():
		message.emit("You can only sleep at night. Come back when the sun goes down.")
		return
	_settling = true
	_asked = false
	_label.text = "Getting into the sleeping bag..."
	_set_open(true)


func _on_sleepers_changed(_list: Array[int]) -> void:
	if _asked:
		_settling = false  # the host answered (in, or refused)


func _on_slept(day: int) -> void:
	_settling = false
	_asked = false
	_morning_left = _config.morning_hold_seconds + _config.fade_seconds
	_root.color.a = 1.0
	_label.text = "Good morning! Day %d" % day
	woke.emit(day)
	message.emit("You slept through the night. Day %d. (Game saved)" % day if Net.is_host()
			else "You slept through the night. Day %d." % day)


func _set_open(on: bool) -> void:
	if on == _open:
		return
	_open = on
	toggled.emit(on)


func _build() -> void:
	_root.color = Color(0.01, 0.02, 0.05, 0.0)
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	for pair: Array in [[_label, 40, -30.0, true], [_hint, 20, 30.0, false]]:
		var label: Label = pair[0]
		var font_size: int = pair[1]
		var title: bool = pair[3]
		UiStyle.text(label, font_size, UiStyle.config().cream if title else UiStyle.config().white, title)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.set_anchors_preset(Control.PRESET_CENTER)
		label.offset_left = -500.0
		label.offset_right = 500.0
		var top: float = pair[2]
		label.offset_top = top - 30.0
		label.offset_bottom = top + 30.0
		label.modulate.a = 0.0
		_root.add_child(label)
