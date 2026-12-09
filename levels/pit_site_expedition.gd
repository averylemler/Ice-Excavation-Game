class_name PitSiteExpedition
extends Node
## Wires expeditions into the pit level: makes the ExpeditionService (under
## Services, so its RPC path is the same on every PC), registers it with
## GameSession, gives the level each site's sky, fog and sun, and shows a
## banner when a new expedition starts. Owned by levels/pit_site.gd.
## Must NOT contain gameplay rules (they live in ExpeditionService).

const CONFIG: ExpeditionConfig = preload("res://data/expedition/expedition_config.tres")

var service: ExpeditionService = ExpeditionService.new()

var _environment: Environment = null
var _sun: DirectionalLight3D = null
var _show_message: Callable = Callable()


## Makes the service under `services` and follows it.
func setup(services: Node, environment: Environment, sun: DirectionalLight3D) -> void:
	name = "ExpeditionSite"
	_environment = environment
	_sun = sun
	service.name = "ExpeditionService"
	service.config = CONFIG
	services.add_child(service)
	GameSession.expedition = service
	service.expedition_started.connect(_on_started)


## The HUD's message line (set once the HUD is ready); applies the current look.
func bind_hud(show_message: Callable) -> void:
	_show_message = show_message
	_on_started(service.number, service.site(), false)


func _on_started(number: int, site: ExpeditionSite, fresh: bool) -> void:
	ExpeditionLook.apply(site, _environment, _sun)
	if fresh and _show_message.is_valid():
		_show_message.call("Expedition %d: %s. %s" % [number, site.display_name, site.blurb])
