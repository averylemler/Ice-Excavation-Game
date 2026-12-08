class_name MuseumCheats
## Console commands and the F3 panel for the owl's museum. Registered by the level.


## Adds the "Museum" debug panel and this system's commands.
static func register(overlay: DebugOverlay, console: CheatConsole, museum: Museum, get_player: Callable) -> void:
	overlay.register_panel("Museum", museum.debug_lines)
	console.register(&"museum_visit", "Teleport to the front of the owl's museum",
		func(_args: PackedStringArray) -> String:
			var player: PlayerController = get_player.call() as PlayerController
			if player == null:
				return "no player"
			player.teleport_to(museum.visitor_spot())
			return "at the museum")
	console.register(&"owl_say", "owl_say <text>: make the owl curator say something",
		func(args: PackedStringArray) -> String:
			museum.owl.say(" ".join(args) if not args.is_empty() else "Hoo!", museum.config.speech_seconds)
			return "the owl speaks")
