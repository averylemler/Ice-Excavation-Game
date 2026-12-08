class_name VillageSite
extends Node3D
## Puts the polar bear's stand and village into the level and wires them up,
## so the level only needs a few lines: places the stand on the camp deck
## facing the camp, builds the stand's looks (BearStandView), the village
## (VillageView), and moves the village when a pit of another size is built.
## Must NOT contain gameplay rules (those are in VillageService).

var view: VillageView = VillageView.new()
var stand_view: BearStandView = BearStandView.new()

var _service: VillageService = null


## Wires everything. `stand` is the level's sell station (press E to sell).
func setup(service: VillageService, economy: EconomyService, upgrades: UpgradeService, pit: PitService,
		stand: Node3D) -> void:
	_service = service
	service.setup(economy, pit.config)
	var config: VillageConfig = service.config
	var at: Vector2 = config.stand_on_deck
	stand.position = Vector3(at.x, pit.config.deck_height, at.y)
	var to_camp: Vector2 = -at.normalized()
	stand.rotation.y = atan2(to_camp.x, to_camp.y)
	stand_view.name = "StandLooks"
	stand.add_child(stand_view)
	stand_view.bind(service, economy, upgrades, config.stand_model, config.stand_model_scale)
	view.name = "VillageView"
	add_child(view)
	var home: Vector3 = stand.position + stand.basis * Vector3(0.0, 0.0, -stand_view.bear_spot())
	view.bind(service, pit.config, home, stand.rotation.y)
	view.bear_left.connect(stand_view.set_bear_away.bind(true))
	view.bear_returned.connect(stand_view.set_bear_away.bind(false))
	pit.pit_started.connect(func(_seed: int, _fresh: bool) -> void: view.place())


## Adds the F3 "Village" panel and the village cheats.
func register_debug(overlay: DebugOverlay, console: CheatConsole, get_player: Callable) -> void:
	overlay.register_panel("Village", func() -> PackedStringArray:
		var lines: PackedStringArray = _service.debug_lines()
		lines.append_array(view.debug_lines())
		return lines)
	VillageCheats.register(console, _service, view, get_player)
