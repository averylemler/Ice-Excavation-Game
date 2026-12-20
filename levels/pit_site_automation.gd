class_name PitSiteAutomation
extends Node
## Wires automation into the pit level: the Ice Robot, Hopper and Conveyor
## services (features/automation/), bear workers (features/workers/) and
## depth milestones (features/milestones/), their views, the G / V / N / M
## keys and the bear list (job board E, right-click a bear) for the local player, the ice shell
## robots and bears leave around every find, and the debug panels and cheats.
## Owned by levels/pit_site.gd.
## Must NOT contain gameplay rules; those live in the services.

## The bear list opened or closed (the level pauses walking).
signal menu_toggled(is_open: bool)

## Where the bear job board stands on the camp deck (x, z from its centre).
const JOB_BOARD_ON_DECK: Vector2 = Vector2(-4.2, -3.9)

var robots: RobotService = null
var hopper: HopperService = null
var conveyor: ConveyorService = null
var workers: WorkerService = null
var milestones: MilestoneService = null
var view: AutomationView = AutomationView.new()
var worker_view: WorkerView = WorkerView.new()
var roster: BearRoster = BearRoster.new()

var _terrain: PitTerrain = null
var _placer: AutomationPlacer = null
var _show_message: Callable


## Finds the services in `level`, sets them up, adds the views and listens for
## new pits. Call after the level connected its own pit_started handler (the
## finds must be in the ice before their shells are set).
func setup(level: Node3D, terrain: PitTerrain, overlay: DebugOverlay, console: CheatConsole, show_message: Callable) -> void:
	name = "Automation"
	_terrain = terrain
	_show_message = show_message
	robots = level.get_node("%RobotService") as RobotService
	hopper = level.get_node("%HopperService") as HopperService
	conveyor = level.get_node("%ConveyorService") as ConveyorService
	workers = level.get_node("%WorkerService") as WorkerService
	milestones = level.get_node("%MilestoneService") as MilestoneService
	var pit: PitService = level.get_node("%PitService") as PitService
	GameSession.robots = robots
	GameSession.hopper = hopper
	GameSession.conveyor = conveyor
	GameSession.workers = workers
	GameSession.milestones = milestones
	hopper.setup(terrain, pit.config, conveyor)
	var store: Node3D = level.get_node("%BearStand") as Node3D
	var config: WorkerConfig = workers.config
	conveyor.setup(hopper, store, func(at: Vector3) -> bool:
		return WorkerPaths.on_deck(pit.config, terrain, at, config.boardwalk_half_width, config.boardwalk_past_rim))
	robots.setup(terrain, pit.config, hopper)
	workers.setup(terrain, pit.config, robots, hopper, conveyor, store)
	milestones.setup(GameSession.ice, pit.config.depth())
	milestones.milestone_reached.connect(func(index: int) -> void:
		show_message.call("Pit milestone! " + milestones.describe(index)))
	view.name = "AutomationView"
	level.add_child(view)
	view.bind(robots, hopper, conveyor)
	worker_view.name = "WorkerView"
	level.add_child(worker_view)
	var deck_y: float = pit.config.deck_height
	worker_view.bind(workers, robots, hopper, conveyor, Vector3(JOB_BOARD_ON_DECK.x, deck_y, JOB_BOARD_ON_DECK.y))
	workers.wave_at = Vector3(JOB_BOARD_ON_DECK.x, deck_y, JOB_BOARD_ON_DECK.y + 1.9)  # diggers wave in front of the board
	var layer: CanvasLayer = CanvasLayer.new()
	layer.name = "BearMenuLayer"
	layer.layer = 5
	add_child(layer)
	layer.add_child(roster)
	roster.bind(workers)
	roster.toggled.connect(menu_toggled.emit)
	worker_view.board_used.connect(roster.open.bind(-1))
	pit.pit_started.connect(_on_pit_started)
	overlay.register_panel("Ice robots", robots.debug_lines)
	overlay.register_panel("Hopper", hopper.debug_lines)
	overlay.register_panel("Conveyor line", conveyor.debug_lines)
	overlay.register_panel("Bear workers", workers.debug_lines)
	overlay.register_panel("Milestones", milestones.debug_lines)
	AutomationCheats.register(console, robots, hopper, conveyor,
		func() -> AutomationPlacer: return _placer if is_instance_valid(_placer) else null)
	WorkerCheats.register(console, workers, milestones)


## True while the bear list is open.
func menu_open() -> bool:
	return roster.is_open()


## The local player's automation keys (the level's hints read it), or null.
func placer() -> AutomationPlacer:
	return _placer if is_instance_valid(_placer) else null


## The local player spawned: give it the automation keys and the right-click.
func set_player(player: PlayerController) -> void:
	_placer = AutomationPlacer.new()
	_placer.name = "AutomationPlacer"
	player.add_child(_placer)
	_placer.bind(robots, hopper, conveyor, player)
	_placer.message.connect(_show_message)
	var bears: WorkerPlacer = WorkerPlacer.new()
	bears.name = "WorkerPlacer"
	player.add_child(bears)
	bears.bind(player, workers)
	bears.role_menu_requested.connect(roster.open)


# Every PC, after the level built the pit and buried its finds: nothing
# placed or dug yet (a save or the host's data may follow), and a shell
# around every find that robots and bears never cut.
func _on_pit_started(_seed: int, _fresh: bool) -> void:
	var shells: Array[AABB] = []
	for find: Specimen in GameSession.specimen.finds:
		shells.append(find.bounds().grow(robots.config.find_shell))
	_terrain.set_shell_boxes(shells)
	robots.reset_for_new_pit()
	hopper.reset_for_new_pit()
	conveyor.reset_for_new_pit()
	workers.reset_for_new_pit()
	milestones.reset_for_new_pit()
