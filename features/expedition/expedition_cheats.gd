class_name ExpeditionCheats
## Console commands and the F3 "Expedition" panel. Registered by the level.


## Adds the "Expedition" debug panel and this system's commands.
static func register(overlay: DebugOverlay, console: CheatConsole, expedition: ExpeditionService) -> void:
	overlay.register_panel("Expedition", expedition.debug_lines)
	console.register(&"expedition_next", "Start the next expedition now (even if the giant find isn't claimed)",
		func(_args: PackedStringArray) -> String:
			if not Net.is_host():
				return "host only"
			expedition.host_force_next()
			return "expedition %d at %s" % [expedition.number, expedition.site().display_name])
	console.register(&"expedition_claim", "Claim this pit's giant final find from anywhere",
		func(_args: PackedStringArray) -> String:
			GameSession.pit.request_claim_final()
			return "claim requested")
	console.register(&"expedition_missing", "List the kinds of find not collected yet (new pits bury these first)",
		func(_args: PackedStringArray) -> String:
			var missing: PackedStringArray = GameSession.collection.missing_ids()
			return "%d missing: %s" % [missing.size(), ", ".join(missing)])
