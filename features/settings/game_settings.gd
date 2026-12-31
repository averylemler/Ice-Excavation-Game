class_name GameSettings
extends RefCounted
## The player's own settings (three volumes, mouse sensitivity, graphics level,
## pounds or kilograms for ice, control tips, next goal and first-time hints on
## or off, and which hints this player has seen),
## kept in user://settings.cfg on this PC only (never saved with a pit or sent
## to other players). One shared instance: GameSettings.current().
## Changing a value saves it and emits `changed`; levels listen and apply the
## graphics level to their own sun, environment and ice (apply_graphics).

## Emitted after any value changes.
signal changed()

const CONFIG: SettingsConfig = preload("res://data/settings/settings_config.tres")
const SECTION: String = "settings"

static var _current: GameSettings = null
## Where the file lives (tests point it elsewhere).
static var path: String = "user://settings.cfg"

var volume: float = 0.8
## Digging, machines, bears and menus (0..1), under the main volume.
var effects_volume: float = 1.0
## Wind and the pit's air (0..1), under the main volume.
var ambience_volume: float = 0.8
var sensitivity: float = 1.0
var quality: int = 1
## Unit ice weights are shown in (IceWeight.LBS or IceWeight.KG).
var weight_unit: int = 0
## Show the control tips in the bottom left corner (ContextHints).
var control_tips: bool = true
## Show the next goal, its arrow and the bear that leads the first dig (Guide).
var next_goal: bool = true
## Show a hint the first time something new turns up (GuideHints).
var first_hints: bool = true
## Ids of the hints this player has seen.
var seen_hints: PackedStringArray = PackedStringArray()


## The shared settings, loaded from disk the first time.
static func current() -> GameSettings:
	if _current == null:
		_current = GameSettings.new()
		_current.load_file()
		_current.apply_audio()
	return _current


## Reads the file (missing values keep the defaults).
func load_file() -> void:
	volume = CONFIG.default_volume
	effects_volume = CONFIG.default_effects_volume
	ambience_volume = CONFIG.default_ambience_volume
	sensitivity = 1.0
	quality = CONFIG.default_quality
	weight_unit = CONFIG.default_weight_unit
	control_tips = CONFIG.default_control_tips
	next_goal = CONFIG.default_next_goal
	first_hints = CONFIG.default_first_hints
	seen_hints = PackedStringArray()
	var file: ConfigFile = ConfigFile.new()
	if file.load(path) == OK:
		var v: float = file.get_value(SECTION, "volume", volume)
		var sens: float = file.get_value(SECTION, "sensitivity", sensitivity)
		var q: int = file.get_value(SECTION, "quality", quality)
		volume = clampf(v, 0.0, 1.0)
		var effects: float = file.get_value(SECTION, "effects_volume", effects_volume)
		var ambience: float = file.get_value(SECTION, "ambience_volume", ambience_volume)
		effects_volume = clampf(effects, 0.0, 1.0)
		ambience_volume = clampf(ambience, 0.0, 1.0)
		sensitivity = clampf(sens, CONFIG.sensitivity_range.x, CONFIG.sensitivity_range.y)
		quality = clampi(q, 0, CONFIG.presets.size() - 1)
		var unit: int = file.get_value(SECTION, "weight_unit", weight_unit)
		weight_unit = clampi(unit, 0, 1)
		control_tips = file.get_value(SECTION, "control_tips", control_tips) == true
		next_goal = file.get_value(SECTION, "next_goal", next_goal) == true
		first_hints = file.get_value(SECTION, "first_hints", first_hints) == true
		seen_hints = file.get_value(SECTION, "seen_hints", seen_hints)


## Sets master volume (0..1).
func set_volume(value: float) -> void:
	volume = clampf(value, 0.0, 1.0)
	apply_audio()
	_save()


## Sets the volume of digging, machines, bears and menus (0..1).
func set_effects_volume(value: float) -> void:
	effects_volume = clampf(value, 0.0, 1.0)
	apply_audio()
	_save()


## Sets the volume of the wind and the pit's air (0..1).
func set_ambience_volume(value: float) -> void:
	ambience_volume = clampf(value, 0.0, 1.0)
	apply_audio()
	_save()


## Sets the mouse sensitivity multiplier.
func set_sensitivity(value: float) -> void:
	sensitivity = clampf(value, CONFIG.sensitivity_range.x, CONFIG.sensitivity_range.y)
	_save()


## Sets the graphics level (index into SettingsConfig.presets).
func set_quality(index: int) -> void:
	quality = clampi(index, 0, CONFIG.presets.size() - 1)
	_save()


## Sets the unit ice weights are shown in (IceWeight.LBS or IceWeight.KG).
func set_weight_unit(unit: int) -> void:
	weight_unit = clampi(unit, 0, 1)
	_save()


## Shows or hides the control tips in the bottom left corner.
func set_control_tips(on: bool) -> void:
	control_tips = on
	_save()


## Shows or hides the next goal and the bear's help.
func set_next_goal(on: bool) -> void:
	next_goal = on
	_save()


## Turns the first-time hints on or off.
func set_first_hints(on: bool) -> void:
	first_hints = on
	_save()


## True if this player has seen hint `id`.
func has_seen_hint(id: StringName) -> bool:
	return seen_hints.has(String(id))


## Remembers that hint `id` was shown (no `changed`: nothing else depends on it).
func mark_hint_seen(id: StringName) -> void:
	if not has_seen_hint(id):
		seen_hints.append(String(id))
		_write()


## Forgets the seen hints, so each shows once more.
func forget_hints() -> void:
	seen_hints.clear()
	_write()


## The current graphics level.
func preset() -> GraphicsPreset:
	return CONFIG.presets[quality]


## Sets the volume of every audio bus (default_bus_layout.tres).
func apply_audio() -> void:
	_set_bus(&"Master", volume)
	_set_bus(&"Effects", effects_volume)
	_set_bus(&"Interface", effects_volume)
	_set_bus(&"Ambience", ambience_volume)


static func _set_bus(bus: StringName, share: float) -> void:
	var index: int = AudioServer.get_bus_index(bus)
	if index >= 0:
		AudioServer.set_bus_volume_db(index, linear_to_db(maxf(share, 0.0001)))
		AudioServer.set_bus_mute(index, share <= 0.0)


## Applies the graphics level to a viewport, its environment and sun.
## The ice shader detail is applied by the ice system (IceTerrain.set_detail).
func apply_graphics(viewport: Viewport, env: Environment, sun: DirectionalLight3D) -> void:
	var p: GraphicsPreset = preset()
	viewport.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if p.render_scale < 0.999 else Viewport.SCALING_3D_MODE_BILINEAR
	viewport.scaling_3d_scale = p.render_scale
	viewport.msaa_3d = p.msaa as Viewport.MSAA
	if env != null:
		env.ssao_enabled = p.ssao
		env.glow_enabled = p.glow
	if sun != null:
		sun.shadow_enabled = p.shadows
		sun.directional_shadow_max_distance = p.shadow_distance


## Lines for the debug overlay's Settings panel.
func debug_lines() -> PackedStringArray:
	var p: GraphicsPreset = preset()
	return PackedStringArray([
		"graphics %s: render %.0f %%, msaa %d, shadows %s, ssao %s, ice detail %d" % [p.display_name,
			p.render_scale * 100.0, p.msaa, p.shadows, p.ssao, p.ice_detail],
		"volume %.0f %% (effects %.0f, wind %.0f), mouse sensitivity %.2fx, ice in %s" % [volume * 100.0,
			effects_volume * 100.0, ambience_volume * 100.0, sensitivity,
			"kg" if weight_unit == 1 else "lbs"],
		"control tips %s, next goal %s, first-time hints %s (%d seen)" % ["on" if control_tips else "off",
			"on" if next_goal else "off", "on" if first_hints else "off", seen_hints.size()],
		"FPS %d" % Engine.get_frames_per_second(),
	])


func _save() -> void:
	_write()
	changed.emit()


func _write() -> void:
	var file: ConfigFile = ConfigFile.new()
	file.set_value(SECTION, "volume", volume)
	file.set_value(SECTION, "effects_volume", effects_volume)
	file.set_value(SECTION, "ambience_volume", ambience_volume)
	file.set_value(SECTION, "sensitivity", sensitivity)
	file.set_value(SECTION, "quality", quality)
	file.set_value(SECTION, "weight_unit", weight_unit)
	file.set_value(SECTION, "control_tips", control_tips)
	file.set_value(SECTION, "next_goal", next_goal)
	file.set_value(SECTION, "first_hints", first_hints)
	file.set_value(SECTION, "seen_hints", seen_hints)
	file.save(path)
