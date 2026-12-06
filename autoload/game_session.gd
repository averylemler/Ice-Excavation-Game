extends Node
## Autoload "GameSession": the one place to reach the live services of the
## current dig (ice, specimen, inventory, economy, upgrades, progression).
## The level (levels/dig_site.gd) calls begin() when it loads and end() when it
## unloads. Must NOT contain game logic or hold game state itself.

signal session_began()
signal session_ending()

var ice: IceService = null
var specimen: SpecimenService = null
var inventory: InventoryService = null
var economy: EconomyService = null
var upgrades: UpgradeService = null
var progression: ProgressionService = null


## Registers the services of the level that just loaded.
func begin(p_ice: IceService, p_specimen: SpecimenService, p_inventory: InventoryService,
		p_economy: EconomyService, p_upgrades: UpgradeService, p_progression: ProgressionService) -> void:
	ice = p_ice
	specimen = p_specimen
	inventory = p_inventory
	economy = p_economy
	upgrades = p_upgrades
	progression = p_progression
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
	progression = null
	Log.info(&"app", "Game session ended")


## True while a dig level is loaded and its services are registered.
func is_active() -> bool:
	return ice != null
