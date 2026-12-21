class_name VillageSite
extends Node3D
## Puts the polar bear's stand and village into the level and wires them up,
## so the level only needs a few lines: places the stand at the pit's edge
## (to the right of Bearville, facing the pit), builds the stand's looks (BearStandView), the village
## (VillageView), and moves the village when a pit of another size is built.
## Must NOT contain gameplay rules (those are in VillageService).

## The bear's stand moved to the pit's edge (a pit of another size was built).
signal stand_moved()

var view: VillageView = VillageView.new()
var stand_view: BearStandView = BearStandView.new()

var _service: VillageService = null
var _stand: Node3D = null
var _pit: PitService = null


## Wires everything. `stand` is the level's sell station (press E to sell).
func setup(service: VillageService, economy: EconomyService, upgrades: UpgradeService, pit: PitService,
		stand: Node3D) -> void:
	_service = service
	service.setup(economy, pit.config)
	var config: VillageConfig = service.config
	_stand = stand
	_pit = pit
	_place_stand()
	stand_view.name = "StandLooks"
	stand.add_child(stand_view)
	stand_view.bind(service, economy, upgrades, config.stand_model, config.stand_model_scale)
	view.name = "VillageView"
	add_child(view)
	view.bind(service, pit.config, _home(), stand.rotation.y)
	view.bear_left.connect(stand_view.set_bear_away.bind(true))
	view.bear_returned.connect(stand_view.set_bear_away.bind(false))
	pit.pit_started.connect(func(_seed: int, _fresh: bool) -> void:
		_place_stand()
		view.set_home(_home(), stand.rotation.y)
		view.place())


# The stand goes to the pit's edge, to the right of the town (Avery),
# facing the pit.
func _place_stand() -> void:
	var at: Vector3 = VillageLayout.new(_service.config, _pit.config).stand()
	_stand.position = at
	var to_camp: Vector2 = -Vector2(at.x, at.z).normalized()
	_stand.rotation.y = atan2(to_camp.x, to_camp.y)
	stand_moved.emit()


# Where the bear waits, behind the counter (world).
func _home() -> Vector3:
	return _stand.position + _stand.basis * Vector3(0.0, 0.0, -stand_view.bear_spot())


## Adds the F3 "Village" panel and the village cheats.
func register_debug(overlay: DebugOverlay, console: CheatConsole, get_player: Callable) -> void:
	overlay.register_panel("Village", func() -> PackedStringArray:
		var lines: PackedStringArray = _service.debug_lines()
		lines.append_array(view.debug_lines())
		return lines)
	VillageCheats.register(console, _service, view, get_player)
