class_name PitSiteDebug
## Registers every debug overlay panel and cheat of the open pit level
## (levels/pit_site.gd). The services come from GameSession; the level hands
## over the nodes only it owns. Replaces levels/level_common.gd (2026-12-08).
## Must NOT contain gameplay rules.


## Debug overlay panels and cheats of every system in the pit level.
## `get_player` and `get_placer` return the local player's nodes or null.
static func register(overlay: DebugOverlay, console: CheatConsole, coop: CoopService, terrain: PitTerrain,
		cold_cases: ColdCaseService, village_site: VillageSite, museum: Museum, expedition: ExpeditionService,
		scanner: Scanner,
		chamber: PitChamber, get_player: Callable, get_placer: Callable) -> void:
	overlay.register_panel("Pit", GameSession.pit.debug_lines)
	overlay.register_panel("Chamber", chamber.debug_lines)
	overlay.register_panel("Machines", GameSession.machines.debug_lines)
	overlay.register_panel("Rumors", GameSession.rumors.debug_lines)
	overlay.register_panel("Scanner", scanner.debug_lines)
	overlay.register_panel("Collection", GameSession.collection.debug_lines)
	overlay.register_panel("Settings", GameSettings.current().debug_lines)
	SettingsCheats.register(console)
	SpeedCheats.register(overlay, console)
	CollectionCheats.register(console, GameSession.collection)
	overlay.register_panel("Cases", cold_cases.debug_lines)
	ColdCaseCheats.register(console, cold_cases, GameSession.collection)
	village_site.register_debug(overlay, console, get_player)
	MuseumCheats.register(overlay, console, museum, get_player)
	ExpeditionCheats.register(overlay, console, expedition)
	HearthstarCheats.register(overlay, console, GameSession.hearthstar)
	overlay.register_panel("Day / night", GameSession.day_night.debug_lines)
	DayNightCheats.register(console, GameSession.day_night)
	_register_general(overlay, console, coop, get_player)
	PitCheats.register(console, GameSession.pit, terrain, GameSession.ice, GameSession.specimen, chamber,
			get_player)
	MachineCheats.register(console, GameSession.machines, GameSession.upgrades)
	overlay.register_panel("Rappel", GameSession.rappel.debug_lines)
	RappelCheats.register(console, GameSession.rappel, GameSession.upgrades, get_placer)
	RumorCheats.register(console, GameSession.rumors)


# Panels and cheats of the general systems (network, ice, specimen, pack,
# economy, upgrades, player, save, co-op).
static func _register_general(overlay: DebugOverlay, console: CheatConsole, coop: CoopService,
		get_player: Callable) -> void:
	overlay.register_panel("Network", Net.debug_lines)
	overlay.register_panel("Co-op", coop.debug_lines)
	overlay.register_panel("Save", SaveService.debug_lines)
	CrashCheats.register(overlay, console)
	overlay.register_panel("Steam", Net.steam.debug_lines)
	overlay.register_panel("Ice", GameSession.ice.debug_lines)
	overlay.register_panel("Specimen", GameSession.specimen.debug_lines)
	overlay.register_panel("Pack", GameSession.inventory.debug_lines)
	overlay.register_panel("Economy", GameSession.economy.debug_lines)
	overlay.register_panel("Upgrades", GameSession.upgrades.debug_lines)
	overlay.register_panel("Player", func() -> PackedStringArray:
		var player: PlayerController = get_player.call()
		return player.debug_lines() if player != null else PackedStringArray())
	overlay.register_panel("Tool", func() -> PackedStringArray:
		var player: PlayerController = get_player.call()
		return player.tool_user.debug_lines() if player != null else PackedStringArray())
	SpecimenCheats.register(console, GameSession.specimen, GameSession.ice)
	EconomyCheats.register(console, GameSession.economy)
	InventoryCheats.register(console, GameSession.inventory)
	UpgradeCheats.register(console, GameSession.upgrades)
	PlayerCheats.register(console, get_player)
	SaveCheats.register(console)
	CoopCheats.register(console, coop)
