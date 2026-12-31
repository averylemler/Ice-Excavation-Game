class_name MuseumLight
extends Node
## Makes the ice museum follow the time of day: the ice and windows glow with
## daylight, shafts of sun swing through the hall with the sun, and after dark
## the chandelier and wall lamps shine brighter and the windows glow warm.
## READ-ONLY view of DayNightService and the sun; changes no game state.

var _config: MuseumConfig = null
var _hall: Node3D = null
var _sun: DirectionalLight3D = null
var _clock: DayNightService = null
var _lamps: Dictionary[OmniLight3D, float] = {}
var _tint: MuseumTint = null
var _wait: float = 0.0


## Lights `hall` (the museum, whose space the sun's direction is turned into).
func setup(config: MuseumConfig, hall: Node3D) -> void:
	name = "MuseumLight"
	_config = config
	_hall = hall


## Follows this sun and clock (either may be null: plain daylight).
func follow(sun: DirectionalLight3D, clock: DayNightService) -> void:
	_sun = sun
	_clock = clock
	refresh()


## The lamps to dim by day: each lamp and its brightness at night.
func set_lamps(lamps: Dictionary[OmniLight3D, float]) -> void:
	_lamps = lamps
	refresh()


## Colours the ice, the windows, the signs and the lamplight.
func set_tint(tint: MuseumTint) -> void:
	_tint = tint
	tint.paint(_config)
	refresh()


## Sets the light for the time it is now.
func refresh() -> void:
	_wait = _config.light_update_seconds
	var day: float = 1.0 - (_clock.darkness() if _clock != null else 0.0)
	for lamp: OmniLight3D in _lamps:
		lamp.light_energy = _lamps[lamp] * lerpf(1.0, _config.lamp_by_day, day)
		if _tint != null:
			lamp.light_color = _tint.lamp
	var level: int = GameSettings.current().preset().ice_detail
	for ice: ShaderMaterial in [_config.ice_material, _config.crystal_material]:
		ice.set_shader_parameter(&"daylight", day)
		ice.set_shader_parameter(&"detail", level)
	_config.pane_material.set_shader_parameter(&"daylight", day)
	var way: Vector3 = Vector3(0.0, -1.0, 0.0)
	if _sun != null and _hall.is_inside_tree():
		way = _hall.global_basis.inverse() * -_sun.global_basis.z
	_config.shaft_material.set_shader_parameter(&"sun_way", way)
	_config.shaft_material.set_shader_parameter(&"sun_power", clampf(day * 2.0 - 1.0, 0.0, 1.0))


func _process(delta: float) -> void:
	_wait -= delta
	if _wait <= 0.0:
		refresh()
