class_name SettingsPanel
extends ScrollContainer
## Settings controls (main, effects and wind volume, mouse sensitivity, graphics level, ice weight
## unit, control tips, next goal and first-time hints on or off), used by the
## title screen and the pit menu's Settings tab, and a Controls button that
## shows every key (ControlsList). Writes to GameSettings only.
## Scrolls vertically so the long controls list never runs off the screen;
## the parent gives it its height (expand-fill or a minimum size).

var _volume: HSlider = HSlider.new()
var _effects: HSlider = HSlider.new()
var _ambience: HSlider = HSlider.new()
var _sensitivity: HSlider = HSlider.new()
var _quality: OptionButton = OptionButton.new()
var _weight_unit: OptionButton = OptionButton.new()
var _control_tips: CheckButton = CheckButton.new()
var _next_goal: CheckButton = CheckButton.new()
var _first_hints: CheckButton = CheckButton.new()
var _volume_label: Label = Label.new()
var _effects_label: Label = Label.new()
var _ambience_label: Label = Label.new()
var _sensitivity_label: Label = Label.new()
var _box: VBoxContainer = VBoxContainer.new()


func _ready() -> void:
	var settings: GameSettings = GameSettings.current()
	horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_box.add_theme_constant_override("separation", 10)
	add_child(_box)
	_volume_row(_volume_label, _volume, settings.volume, settings.set_volume)
	_volume_row(_effects_label, _effects, settings.effects_volume, settings.set_effects_volume)
	_volume_row(_ambience_label, _ambience, settings.ambience_volume, settings.set_ambience_volume)
	_row(_sensitivity_label, _sensitivity)
	_sensitivity.min_value = GameSettings.CONFIG.sensitivity_range.x
	_sensitivity.max_value = GameSettings.CONFIG.sensitivity_range.y
	_sensitivity.step = 0.05
	_sensitivity.value = settings.sensitivity
	_sensitivity.value_changed.connect(func(v: float) -> void:
		settings.set_sensitivity(v)
		_update_labels())
	var graphics: Label = Label.new()
	graphics.text = "Graphics"
	_box.add_child(graphics)
	for p: GraphicsPreset in GameSettings.CONFIG.presets:
		_quality.add_item(p.display_name)
	_quality.selected = settings.quality
	_quality.item_selected.connect(func(i: int) -> void: settings.set_quality(i))
	_box.add_child(_quality)
	var hint: Label = Label.new()
	hint.text = "Lower graphics if the game lags deep in the pit."
	hint.modulate = Color(1, 1, 1, 0.6)
	_box.add_child(hint)
	var weight: Label = Label.new()
	weight.text = "Ice weight"
	_box.add_child(weight)
	_weight_unit.add_item("Pounds (lbs)", IceWeight.LBS)
	_weight_unit.add_item("Kilograms (kg)", IceWeight.KG)
	_weight_unit.selected = _weight_unit.get_item_index(settings.weight_unit)
	_weight_unit.item_selected.connect(func(i: int) -> void: settings.set_weight_unit(_weight_unit.get_item_id(i)))
	_box.add_child(_weight_unit)
	_control_tips.text = "Control tips (bottom left)"
	_control_tips.button_pressed = settings.control_tips
	_control_tips.toggled.connect(func(on: bool) -> void: settings.set_control_tips(on))
	_box.add_child(_control_tips)
	_build_guide(settings)
	_box.add_child(HSeparator.new())
	var controls: ControlsList = ControlsList.new()
	controls.visible = false
	var toggle: Button = Button.new()
	toggle.text = "Show all controls"
	toggle.pressed.connect(func() -> void:
		controls.visible = not controls.visible
		toggle.text = "Hide controls" if controls.visible else "Show all controls")
	_box.add_child(toggle)
	_box.add_child(controls)
	_update_labels()


# The next goal, the first-time hints, and seeing the hints again.
func _build_guide(settings: GameSettings) -> void:
	_next_goal.text = "Next goal and the bear's help (top left)"
	_next_goal.button_pressed = settings.next_goal
	_next_goal.toggled.connect(func(on: bool) -> void: settings.set_next_goal(on))
	_box.add_child(_next_goal)
	_first_hints.text = "Hints the first time something is new (top right)"
	_first_hints.button_pressed = settings.first_hints
	_first_hints.toggled.connect(func(on: bool) -> void: settings.set_first_hints(on))
	_box.add_child(_first_hints)
	var again: Button = Button.new()
	again.text = "Show every hint again"
	again.pressed.connect(func() -> void:
		settings.forget_hints()
		again.text = "Hints will show again")
	_box.add_child(again)


func _row(label: Label, slider: HSlider) -> void:
	_box.add_child(label)
	slider.custom_minimum_size = Vector2(320, 24)
	_box.add_child(slider)


# A 0 to 100 % slider that calls `apply` with the new share.
func _volume_row(label: Label, slider: HSlider, value: float, apply: Callable) -> void:
	_row(label, slider)
	slider.min_value = 0.0
	slider.max_value = 1.0
	slider.step = 0.05
	slider.value = value
	slider.value_changed.connect(func(v: float) -> void:
		apply.call(v)
		_update_labels())


func _update_labels() -> void:
	_volume_label.text = "Volume  %d %%" % roundi(_volume.value * 100.0)
	_effects_label.text = "Sound effects  %d %%" % roundi(_effects.value * 100.0)
	_ambience_label.text = "Wind and background  %d %%" % roundi(_ambience.value * 100.0)
	_sensitivity_label.text = "Mouse sensitivity  %.2fx" % _sensitivity.value
