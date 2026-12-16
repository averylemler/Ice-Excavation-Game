class_name DayNightView
extends Node3D
## Shows the time of day on every PC: moves the sun (and the moon at night),
## colours the sky and fog, dims the glow inside the ice, lights the camp
## lanterns after dark, puts the clock on screen and a message at dusk,
## nightfall and sunrise. Reads DayNightService; the base look of each
## expedition site comes from its ExpeditionSite. Made by PitSiteExpedition.
## Must NOT change game state.

## A line for the HUD's message area.
signal message(text: String)

@export var config: DayNightConfig

var _clock: DayNightService = null
var _site: ExpeditionSite = null
var _environment: Environment = null
var _sun: DirectionalLight3D = null
var _ice: ShaderMaterial = null
var _ground: DayNightLook.Ground = DayNightLook.Ground.new()
var _lanterns: Array[OmniLight3D] = []
var _bulb: StandardMaterial3D = StandardMaterial3D.new()
var _pole: StandardMaterial3D = StandardMaterial3D.new()
var _wait: float = 0.0
var _shown_dark: float = -1.0
var _hud_clock: DayClock = DayClock.new()


## Follows `clock` and lights `environment`, `sun` and the ice (`ice_material`, may be null).
func bind(clock: DayNightService, environment: Environment, sun: DirectionalLight3D, ice_material: ShaderMaterial) -> void:
	_clock = clock
	_environment = environment
	_sun = sun
	_ice = ice_material
	var sky: ProceduralSkyMaterial = environment.sky.sky_material as ProceduralSkyMaterial \
			if environment.sky != null else null
	if sky != null:
		_ground.bottom = sky.ground_bottom_color
		_ground.horizon = sky.ground_horizon_color
	clock.dusk_near.connect(func(_day: int) -> void:
		message.emit("The sun is going down. Night falls in a minute."))
	clock.night_started.connect(func(day: int, fresh: bool) -> void:
		if fresh:
			message.emit("Night %d. It's dark out: a lamp helps." % day))
	clock.day_started.connect(func(day: int, fresh: bool) -> void:
		if fresh:
			message.emit("Sunrise. Day %d begins." % day))
	_hud_clock.bind(clock)
	refresh()


## The expedition site whose sky, fog and sun the day starts from.
func set_site(site: ExpeditionSite) -> void:
	_site = site
	refresh()


## Redraws the light now (after a site change or a clock jump).
func refresh() -> void:
	_wait = 0.0
	if _clock == null or _site == null:
		return
	var dark: float = _clock.darkness()
	DayNightLook.apply(_site, config, dark, _clock.sun_progress(), _environment, _sun, _ground, _ice)
	_shown_dark = dark
	var lit: float = smoothstep(0.25, 0.75, dark)
	for lamp: OmniLight3D in _lanterns:
		lamp.light_energy = config.lantern_energy * lit
		lamp.visible = lit > 0.0
	_bulb.emission_energy_multiplier = lerpf(0.2, 3.0, lit)


func _ready() -> void:
	name = "DayNight"
	_bulb.albedo_color = config.lantern_color
	_bulb.emission_enabled = true
	_bulb.emission = config.lantern_color
	_pole.albedo_color = config.lantern_pole_color
	var bulb_mesh: SphereMesh = SphereMesh.new()
	bulb_mesh.radius = 0.12
	bulb_mesh.height = 0.24
	bulb_mesh.material = _bulb
	for spot: Vector3 in config.lantern_spots:
		var lamp: OmniLight3D = OmniLight3D.new()
		lamp.name = "Lantern"
		lamp.omni_range = config.lantern_range
		lamp.light_color = config.lantern_color
		lamp.shadow_enabled = false
		lamp.position = spot
		add_child(lamp)
		_lanterns.append(lamp)
		var bulb: MeshInstance3D = MeshInstance3D.new()
		bulb.mesh = bulb_mesh
		bulb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		lamp.add_child(bulb)
		var pole: MeshInstance3D = MeshInstance3D.new()
		var pole_mesh: CylinderMesh = CylinderMesh.new()
		pole_mesh.top_radius = 0.04
		pole_mesh.bottom_radius = 0.05
		pole_mesh.height = spot.y
		pole_mesh.material = _pole
		pole.mesh = pole_mesh
		pole.position = Vector3(0.0, -spot.y * 0.5 - 0.1, 0.0)
		lamp.add_child(pole)
	var layer: CanvasLayer = CanvasLayer.new()
	layer.name = "ClockLayer"
	add_child(layer)
	layer.add_child(_hud_clock)


func _process(delta: float) -> void:
	if _clock == null:
		return
	_wait -= delta
	# A big jump (cheat, load) redraws at once; otherwise a few times a second.
	if _wait <= 0.0 or absf(_clock.darkness() - _shown_dark) > 0.1:
		refresh()
		_wait = config.look_update_seconds
