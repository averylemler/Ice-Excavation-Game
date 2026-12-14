class_name PitSiteAutomation
extends Node
## Wires automation into the pit level: the Ice Robot, Hopper and Conveyor
## services (features/automation/), their view, the G / V / N / M keys on the
## local player, the ice shell robots leave around every find, and the debug
## panels and cheats. Owned by levels/pit_site.gd.
## Must NOT contain gameplay rules; those live in the services.

var robots: RobotService = null
var hopper: HopperService = null
var conveyor: ConveyorService = null
var view: AutomationView = AutomationView.new()

var _terrain: PitTerrain = null
var _placer: AutomationPlacer = null
var _show_message: Callable


## Finds the services in `level`, sets them up, adds the view and listens for
## new pits. Call after the level connected its own pit_started handler (the
## finds must be in the ice before their shells are set).
func setup(level: Node3D, terrain: PitTerrain, overlay: DebugOverlay, console: CheatConsole, show_message: Callable) -> void:
	name = "Automation"
	_terrain = terrain
	_show_message = show_message
	robots = level.get_node("%RobotService") as RobotService
	hopper = level.get_node("%HopperService") as HopperService
	conveyor = level.get_node("%ConveyorService") as ConveyorService
	var pit: PitService = level.get_node("%PitService") as PitService
	GameSession.robots = robots
	GameSession.hopper = hopper
	GameSession.conveyor = conveyor
	hopper.setup(terrain, pit.config, conveyor)
	conveyor.setup(hopper)
	robots.setup(terrain, pit.config, hopper)
	view.name = "AutomationView"
	level.add_child(view)
	view.bind(robots, hopper, conveyor)
	pit.pit_started.connect(_on_pit_started)
	overlay.register_panel("Ice robots", robots.debug_lines)
	overlay.register_panel("Hopper", hopper.debug_lines)
	overlay.register_panel("Conveyor line", conveyor.debug_lines)
	AutomationCheats.register(console, robots, hopper, conveyor,
		func() -> AutomationPlacer: return _placer if is_instance_valid(_placer) else null)


## The local player spawned: give it the automation keys.
func set_player(player: PlayerController) -> void:
	_placer = AutomationPlacer.new()
	_placer.name = "AutomationPlacer"
	player.add_child(_placer)
	_placer.bind(robots, hopper, conveyor, player)
	_placer.message.connect(_show_message)


# Every PC, after the level built the pit and buried its finds: nothing
# placed yet (a save or the host's data may follow), and a shell around
# every find that robots never cut.
func _on_pit_started(_seed: int, _fresh: bool) -> void:
	var shells: Array[AABB] = []
	for find: Specimen in GameSession.specimen.finds:
		shells.append(find.bounds().grow(robots.config.find_shell))
	_terrain.set_shell_boxes(shells)
	robots.reset_for_new_pit()
	hopper.reset_for_new_pit()
	conveyor.reset_for_new_pit()
