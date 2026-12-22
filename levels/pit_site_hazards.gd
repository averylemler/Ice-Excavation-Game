class_name PitSiteHazards
extends Node
## Wires the deep-pit hazards and secrets into the pit level: hidden caves
## (carved from the seed for every pit, chests shown by CaveView), cave-ins
## and support beams (CaveInView, CaveInAlert, BeamPlacer on the local player) and the
## deep cold (ColdMeter for the local player, WarmthBar on screen) and the
## dark (Headlamp, follows the local player's camera). Also
## registers their debug panels and cheats. Owned by levels/pit_site.gd.
## Must NOT contain gameplay rules; those live in the services.

const COLD_CONFIG: ColdConfig = preload("res://data/cold/cold_config.tres")
const HEADLAMP_CONFIG: HeadlampConfig = preload("res://data/headlamp/headlamp_config.tres")

var caves: CaveService = null
var cave_ins: CaveInService = null
var cave_view: CaveView = CaveView.new()
var cave_in_view: CaveInView = CaveInView.new()
var cold: ColdMeter = ColdMeter.new()
var headlamp: Headlamp = Headlamp.new()

var _pit: PitService = null
var _terrain: PitTerrain = null
var _camp: Node3D = null
var _upgrades: UpgradeService = null
var _player: PlayerController = null
var _bar: WarmthBar = WarmthBar.new()
var _alert: CaveInAlert = CaveInAlert.new()


## Finds the services in `level`, adds the views, and listens for new pits.
## Call after the level has connected its own pit_started handler (the ice
## must be built before the caves are carved). show_message: the HUD line.
func setup(level: Node3D, terrain: PitTerrain, camp: Node3D, show_message: Callable) -> void:
	name = "Hazards"
	caves = level.get_node("%CaveService") as CaveService
	cave_ins = level.get_node("%CaveInService") as CaveInService
	_pit = level.get_node("%PitService") as PitService
	_upgrades = level.get_node("%UpgradeService") as UpgradeService
	_terrain = terrain
	_camp = camp
	GameSession.caves = caves
	GameSession.cave_ins = cave_ins
	cave_view.name = "Caves"
	terrain.add_child(cave_view)  # pit space
	cave_view.bind(caves)
	cave_view.message.connect(show_message)
	cave_view.cave_entered.connect(func(_i: int) -> void:
		show_message.call("You broke into a hidden cave! Look for its chest."))
	cave_ins.setup(terrain)
	cave_in_view.name = "CaveIns"
	level.add_child(cave_in_view)
	cave_in_view.bind(cave_ins, terrain)
	cave_in_view.message.connect(show_message)
	cold.name = "Cold"
	cold.config = COLD_CONFIG
	add_child(cold)
	cold.message.connect(show_message)
	var layer: CanvasLayer = CanvasLayer.new()
	layer.name = "ColdLayer"
	add_child(layer)
	layer.add_child(_bar)
	_bar.bind(cold)
	layer.add_child(_alert)
	_alert.bind(cave_ins)
	headlamp.config = HEADLAMP_CONFIG
	add_child(headlamp)
	_pit.pit_started.connect(_on_pit_started)


## The local player spawned: give it the beam key and follow it.
func set_player(player: PlayerController) -> void:
	_player = player
	cave_view.set_player(player)
	cave_in_view.set_player(player)
	_alert.set_player(player)
	cold.bind(player, _camp, _upgrades)
	headlamp.bind(player.camera, _upgrades)
	var placer: BeamPlacer = BeamPlacer.new()
	placer.name = "BeamPlacer"
	player.add_child(placer)
	placer.bind(cave_ins, player)


## The warmth meter's card, for the HUD's bottom left corner.
func warmth_card() -> Control:
	return _bar.card


## The cave-in warning on screen (tests).
func cave_in_alert() -> CaveInAlert:
	return _alert


## Debug panels and cheats for caves, cave-ins, cold and the headlamp.
func register_debug(overlay: DebugOverlay, console: CheatConsole) -> void:
	var get_player: Callable = func() -> PlayerController: return _player if is_instance_valid(_player) else null
	overlay.register_panel("Caves", caves.debug_lines)
	overlay.register_panel("Cave-ins", cave_ins.debug_lines)
	overlay.register_panel("Cold", cold.debug_lines)
	overlay.register_panel("Headlamp", headlamp.debug_lines)
	CaveCheats.register(console, caves, cave_view, get_player)
	CaveInCheats.register(console, cave_ins, get_player)
	ColdCheats.register(console, cold)
	HeadlampCheats.register(console, headlamp)


# Every PC, after the level built the pit: carve this pit's caves from its
# seed (a loaded pit's saved ice replaces them right after, caves included).
func _on_pit_started(seed: int, fresh: bool) -> void:
	var config: PitConfig = _pit.config
	var taken: Array[AABB] = []
	for entry: Dictionary in _pit.layout:
		taken.append(entry["box"])
	for mound: AABB in _pit.mounds:
		taken.append(AABB(Vector3(mound.position.x, -1.0, mound.position.z),
				Vector3(mound.size.x, config.depth() + 2.0, mound.size.z)))
	var camp: Rect2 = config.camp_rect().grow(config.post_radius)
	taken.append(AABB(Vector3(camp.position.x, -1.0, camp.position.y), Vector3(camp.size.x, config.depth() + 2.0, camp.size.y)))
	var list: Array[Dictionary] = CaveLayout.place(caves.config, config, seed, taken)
	for cave: Dictionary in list:
		var box: AABB = cave["box"]
		_terrain.subtract_shape(box.get_center(), CaveLayout.reach(cave),
				func(p: Vector3) -> float: return CaveLayout.distance(cave, p))
	if fresh:
		_terrain.rebuild_soon()
	caves.set_caves(list)
	cave_ins.reset_for_new_pit()
