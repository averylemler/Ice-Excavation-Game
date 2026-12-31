class_name PitSiteExpedition
extends Node
## Wires expeditions and the day and night cycle into the pit level: makes
## the ExpeditionService, the HearthstarService and the DayNightService (under Services, so their
## RPC paths are the same on every PC), registers them with GameSession,
## gives the level each site's sky, fog and sun as the time of day changes
## (DayNightView), and shows a banner when a new expedition starts.
## Owned by levels/pit_site.gd.
## Must NOT contain gameplay rules (they live in the services).

const CONFIG: ExpeditionConfig = preload("res://data/expedition/expedition_config.tres")
const DAY_NIGHT_CONFIG: DayNightConfig = preload("res://data/daynight/day_night_config.tres")
const HEARTHSTAR_CONFIG: HearthstarConfig = preload("res://data/hearthstar/hearthstar_config.tres")
const ICE_MATERIAL: String = "res://features/ice/ice_material.tres"

var service: ExpeditionService = ExpeditionService.new()
var hearthstar: HearthstarService = HearthstarService.new()
var clock: DayNightService = DayNightService.new()
var day_night: DayNightView = DayNightView.new()

var _show_message: Callable = Callable()


## Makes the services under `services` and follows them.
func setup(services: Node, environment: Environment, sun: DirectionalLight3D) -> void:
	name = "ExpeditionSite"
	service.name = "ExpeditionService"
	service.config = CONFIG
	services.add_child(service)
	GameSession.expedition = service
	service.expedition_started.connect(_on_started)
	hearthstar.name = "HearthstarService"
	hearthstar.config = HEARTHSTAR_CONFIG
	services.add_child(hearthstar)
	GameSession.hearthstar = hearthstar
	clock.name = "DayNightService"
	clock.config = DAY_NIGHT_CONFIG
	services.add_child(clock)
	GameSession.day_night = clock
	day_night.config = DAY_NIGHT_CONFIG
	add_child(day_night)
	day_night.bind(clock, environment, sun, load(ICE_MATERIAL) as ShaderMaterial)
	day_night.set_site(service.site())
	day_night.message.connect(func(text: String) -> void:
		if _show_message.is_valid():
			_show_message.call(text))


## The HUD's message line (set once the HUD is ready); applies the current look.
func bind_hud(show_message: Callable) -> void:
	_show_message = show_message
	_on_started(service.number, service.site(), false)


func _on_started(number: int, site: ExpeditionSite, fresh: bool) -> void:
	day_night.set_site(site)
	if fresh and _show_message.is_valid():
		_show_message.call("Expedition %d: %s. %s" % [number, site.display_name, site.blurb])
