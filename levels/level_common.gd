class_name LevelCommon
## Wiring shared by both kinds of level (levels/dig_site.gd and
## levels/pit_site.gd): the debug panels and cheats every level has, and
## switching between the single-block levels and the open pit.
## Must NOT contain gameplay rules.

const LEVELS_SCENE: String = "res://levels/dig_site.tscn"
const PIT_SCENE: String = "res://levels/pit_site.tscn"


## Debug overlay panels and cheats that both levels share.
static func register_shared(overlay: DebugOverlay, console: CheatConsole, coop: CoopService,
		get_player: Callable) -> void:
	overlay.register_panel("Network", Net.debug_lines)
	overlay.register_panel("Co-op", coop.debug_lines)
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
	IceCheats.register(console, GameSession.ice)
	SpecimenCheats.register(console, GameSession.specimen, GameSession.ice)
	EconomyCheats.register(console, GameSession.economy)
	InventoryCheats.register(console, GameSession.inventory)
	UpgradeCheats.register(console, GameSession.upgrades)
	PlayerCheats.register(console, get_player)
	SaveCheats.register(console)
	CoopCheats.register(console, coop)


## Saves and loads the other kind of level. Refused during co-op (everyone
## would have to switch together). Returns "" or the reason it was refused.
static func switch_scene(tree: SceneTree, path: String) -> String:
	if Net.get_peers().size() > 1 or not Net.is_host():
		return "Leave the co-op game first (Tab > Co-op)."
	SaveService.save_now()
	tree.change_scene_to_file.call_deferred(path)
	return ""
