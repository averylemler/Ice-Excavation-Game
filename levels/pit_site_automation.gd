class_name PitSiteAutomation
extends Node
## Wires automation into the pit level: the Ice Robot, Hopper and Conveyor
## services (features/automation/), blueprints (features/blueprints/: the
## machines and belts are built from them), bear workers (features/workers/)
## and depth milestones (features/milestones/), their views, the building
## keys, the bear list (job board E, right-click a bear) and the hopper rename
## box (right-click a hopper) for the local player, the ice shell
## robots and bears leave around every find, and the debug panels and cheats.
## Owned by levels/pit_site.gd.
## Must NOT contain gameplay rules; those live in the services.

## The bear list, the rename box, the sorter box or the sculpture box opened or closed (the level pauses walking).
signal menu_toggled(is_open: bool)

## Where the bear job board stands on the camp deck (x, z from its centre).
const JOB_BOARD_ON_DECK: Vector2 = Vector2(-4.2, -3.9)

var robots: RobotService = null
var hopper: HopperService = null
var conveyor: ConveyorService = null
var line_machines: LineMachineService = null
var blueprints: BlueprintService = null
var workers: WorkerService = null
var milestones: MilestoneService = null
var view: AutomationView = AutomationView.new()
var yard_view: YardView = YardView.new()
var line_machine_view: LineMachineView = LineMachineView.new()
var sculpture_view: SculptureView = SculptureView.new()
var blueprint_view: BlueprintView = BlueprintView.new()
var worker_view: WorkerView = WorkerView.new()
var roster: BearRoster = BearRoster.new()
var rename_box: HopperRenameBox = HopperRenameBox.new()
var sorter_box: SorterBox = SorterBox.new()
var sculpture_box: SculptureBox = SculptureBox.new()

## X on other systems' built things (BlueprintPlacer.take_downs). Fill in
## before the player spawns.
var take_downs: Dictionary[StringName, Callable] = {}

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
	line_machines = level.get_node("%LineMachineService") as LineMachineService
	blueprints = level.get_node("%BlueprintService") as BlueprintService
	workers = level.get_node("%WorkerService") as WorkerService
	milestones = level.get_node("%MilestoneService") as MilestoneService
	var pit: PitService = level.get_node("%PitService") as PitService
	GameSession.robots = robots
	GameSession.hopper = hopper
	GameSession.conveyor = conveyor
	GameSession.line_machines = line_machines
	GameSession.blueprints = blueprints
	GameSession.workers = workers
	GameSession.milestones = milestones
	hopper.setup(terrain, pit.config, conveyor)
	var store: Node3D = level.get_node("%BearStand") as Node3D
	store.set_meta(&"machine", "shop")  # a belt can end at the bear shop's counter
	var config: WorkerConfig = workers.config
	line_machines.setup(conveyor)
	conveyor.setup(hopper, line_machines, store, func(at: Vector3) -> bool:
		return WorkerFloors.on_deck(pit.config, terrain, at, config.boardwalk_half_width, config.boardwalk_past_rim))
	robots.setup(terrain, pit.config, hopper)
	AutomationKinds.register(blueprints, hopper, conveyor, robots, line_machines)
	MachineKinds.register(blueprints, GameSession.machines)
	RappelKinds.register(blueprints, GameSession.rappel)
	BeamKinds.register(blueprints, GameSession.cave_ins)
	workers.setup(terrain, pit.config, robots, hopper, conveyor, line_machines, store)
	milestones.setup(GameSession.ice, pit.config.depth())
	milestones.milestone_reached.connect(func(index: int) -> void:
		show_message.call("Pit milestone! " + milestones.describe(index)))
	view.name = "AutomationView"
	level.add_child(view)
	view.bind(robots, hopper)
	yard_view.name = "YardView"
	level.add_child(yard_view)
	yard_view.bind(hopper, conveyor)
	yard_view.message.connect(show_message)
	line_machine_view.name = "LineMachineView"
	level.add_child(line_machine_view)
	line_machine_view.bind(line_machines, conveyor)
	line_machine_view.sorter_used.connect(sorter_box.open)
	blueprint_view.name = "BlueprintView"
	level.add_child(blueprint_view)
	blueprint_view.bind(blueprints, conveyor.config.fill_rise_seconds)
	worker_view.name = "WorkerView"
	level.add_child(worker_view)
	var deck_y: float = pit.config.deck_height
	worker_view.bind(workers, robots, hopper, conveyor, Vector3(JOB_BOARD_ON_DECK.x, deck_y, JOB_BOARD_ON_DECK.y))
	workers.wave_at = Vector3(JOB_BOARD_ON_DECK.x, deck_y, JOB_BOARD_ON_DECK.y + 1.9)  # diggers wave in front of the board
	sculpture_view.name = "SculptureView"
	level.add_child(sculpture_view)
	sculpture_view.bind(workers.artist, pit)
	sculpture_view.sculpture_used.connect(sculpture_box.open)
	var layer: CanvasLayer = CanvasLayer.new()
	layer.name = "BearMenuLayer"
	layer.layer = 5
	add_child(layer)
	layer.add_child(roster)
	roster.bind(workers, hopper)
	roster.toggled.connect(menu_toggled.emit)
	layer.add_child(rename_box)
	rename_box.bind(hopper)
	rename_box.toggled.connect(menu_toggled.emit)
	layer.add_child(sorter_box)
	sorter_box.bind(line_machines, conveyor)
	sorter_box.toggled.connect(menu_toggled.emit)
	layer.add_child(sculpture_box)
	sculpture_box.bind(workers.artist)
	sculpture_box.toggled.connect(menu_toggled.emit)
	roster.rename_requested.connect(rename_box.open)
	worker_view.board_used.connect(roster.open.bind(-1))
	pit.pit_started.connect(_on_pit_started)
	overlay.register_panel("Ice robots", robots.debug_lines)
	overlay.register_panel("Hopper", hopper.debug_lines)
	overlay.register_panel("Conveyor line", conveyor.debug_lines)
	overlay.register_panel("Line machines", line_machines.debug_lines)
	overlay.register_panel("Bear artist", workers.artist.debug_lines)
	overlay.register_panel("Blueprints", blueprints.debug_lines)
	overlay.register_panel("Bear workers", workers.debug_lines)
	overlay.register_panel("Milestones", milestones.debug_lines)
	AutomationCheats.register(console, robots, hopper, conveyor, placer)
	LineMachineCheats.register(console, line_machines, workers.artist, placer)
	BlueprintCheats.register(console, blueprints)
	WorkerCheats.register(console, workers, milestones)


## True while one of the automation screens is open.
func menu_open() -> bool:
	return roster.is_open() or rename_box.is_open() or sorter_box.is_open() or sculpture_box.is_open()


## Starts placing blueprint `kind` for the local player (build menu cards).
func start_placing(kind: StringName) -> void:
	if placer() != null:
		placer().start(kind)


## The local player's builder: placing anything, the quick keys (the level's hints read it), or null.
func placer() -> AutomationPlacer:
	return _placer if is_instance_valid(_placer) else null


## The local player spawned: give it the automation keys and the right-click.
func set_player(player: PlayerController) -> void:
	_placer = AutomationPlacer.new()
	_placer.name = "AutomationPlacer"
	player.add_child(_placer)
	_placer.bind(robots, conveyor, blueprints, player)
	_placer.take_downs.merge(take_downs)
	_placer.message.connect(_show_message)
	# No chipping while placing: the left click places the blueprint.
	_placer.placing_changed.connect(func(on: bool) -> void:
		player.tool_user.set_active(not on and player.input_enabled))
	var bears: WorkerPlacer = WorkerPlacer.new()
	bears.name = "WorkerPlacer"
	player.add_child(bears)
	bears.bind(player, workers)
	bears.role_menu_requested.connect(roster.open)
	bears.hopper_rename_requested.connect(rename_box.open)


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
	line_machines.reset_for_new_pit()
	blueprints.reset_for_new_pit()
	workers.reset_for_new_pit()
	milestones.reset_for_new_pit()
