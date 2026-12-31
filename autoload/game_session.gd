extends Node
## Autoload "GameSession": the one place to reach the live services of the
## current game (ice, specimen, inventory, economy, upgrades, pit, machines,
## rumors, collection, rappel, village, expedition, caves, cave-ins, robots,
## hopper, conveyor, line machines, blueprints, workers, milestones, day/night clock, saws
## and ice blocks, sleep, tool rack, building and night lights). The level
## (levels/pit_site.gd) calls begin() when it loads and end() when it unloads.
## Must NOT contain game logic or hold game state itself.

signal session_began()
signal session_ending()

var ice: IceService = null
var specimen: SpecimenService = null
var inventory: InventoryService = null
var economy: EconomyService = null
var upgrades: UpgradeService = null
var pit: PitService = null
var machines: MachineService = null
var rumors: RumorService = null
var collection: CollectionService = null
var rappel: RappelService = null
## The polar bear's village. Set by the level right after begin().
var village: VillageService = null
## Which expedition this is (site, giant find). Set by the level right after begin().
var expedition: ExpeditionService = null
## Which pieces of the Hearthstar are found. Set by the level (PitSiteExpedition) right after begin().
var hearthstar: HearthstarService = null
## Hidden caves and cave-ins. Set by the level (PitSiteHazards) right after begin().
var caves: CaveService = null
var cave_ins: CaveInService = null
## Ice Robots, the Hopper and the conveyor line. Set by the level (PitSiteAutomation) right after begin().
var robots: RobotService = null
var hopper: HopperService = null
var conveyor: ConveyorService = null
## Belt Splitters, Sorters, Storage Silos and Ice Polishers. Set by the level (PitSiteAutomation).
var line_machines: LineMachineService = null
## Paid blueprints of machines waiting to be filled with ice. Set by the level (PitSiteAutomation).
var blueprints: BlueprintService = null
## Bear workers and depth milestones. Set by the level (PitSiteAutomation) right after begin().
var workers: WorkerService = null
var milestones: MilestoneService = null
## The day and night clock. Set by the level (PitSiteExpedition) right after begin().
var day_night: DayNightService = null
## Saw lines and the ice blocks they cut free. Set by the level (PitSiteSawing) right after begin().
var saws: SawService = null
var blocks: IceBlockService = null
## Who is asleep in the tent. Set by the level (PitSiteSurvival) right after begin().
var sleep: SleepService = null
## Tools hung on the tool rack, sold back or thrown away. Set by the level (PitSiteToolRack) right after begin().
var tool_rack: ToolRackService = null
## Lampposts, hole covers, bridges and decor, and whether machines have light
## at night. Set by the level (PitSiteBuilding) right after begin().
var building: BuildingService = null
var lights: NightLight = null


## Registers the services of the level that just loaded.
func begin(p_ice: IceService, p_specimen: SpecimenService, p_inventory: InventoryService,
		p_economy: EconomyService, p_upgrades: UpgradeService,
		p_pit: PitService, p_machines: MachineService, p_rumors: RumorService,
		p_collection: CollectionService = null, p_rappel: RappelService = null) -> void:
	pit = p_pit
	rappel = p_rappel
	machines = p_machines
	rumors = p_rumors
	collection = p_collection
	ice = p_ice
	specimen = p_specimen
	inventory = p_inventory
	economy = p_economy
	upgrades = p_upgrades
	Log.info(&"app", "Game session began")
	session_began.emit()


## Clears all service references (level is unloading).
func end() -> void:
	session_ending.emit()
	ice = null
	specimen = null
	inventory = null
	economy = null
	upgrades = null
	pit = null
	machines = null
	rumors = null
	collection = null
	rappel = null
	village = null
	expedition = null
	hearthstar = null
	caves = null
	cave_ins = null
	robots = null
	hopper = null
	conveyor = null
	line_machines = null
	blueprints = null
	workers = null
	milestones = null
	saws = null
	blocks = null
	day_night = null
	sleep = null
	tool_rack = null
	building = null
	lights = null
	Log.info(&"app", "Game session ended")


## Final value of one stat with the team's upgrades applied, or `base` when no
## upgrades are registered (title screen, unit tests). Use this instead of
## writing the null check for GameSession.upgrades again in every service.
func stat(id: StringName, base: float) -> float:
	return upgrades.get_stat(id, base) if upgrades != null else base


## True if the team owns upgrade `id`; false when no upgrades are registered.
func owns(id: StringName) -> bool:
	return upgrades != null and upgrades.is_owned(id)


## True while a dig level is loaded and its services are registered.
func is_active() -> bool:
	return ice != null

