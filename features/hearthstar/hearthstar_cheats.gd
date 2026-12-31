class_name HearthstarCheats
## Console commands and the F3 "Hearthstar" panel. Registered by the level.


## Adds the "Hearthstar" debug panel and this system's commands.
static func register(overlay: DebugOverlay, console: CheatConsole, service: HearthstarService) -> void:
	overlay.register_panel("Hearthstar", service.debug_lines)
	console.register(&"hearthstar_piece", "hearthstar_piece <1-5 | all>: find a piece of the Hearthstar",
		func(args: PackedStringArray) -> String:
			var which: String = args[0] if not args.is_empty() else "1"
			for i: int in service.config.count():
				if which == "all" or which.to_int() == i + 1:
					service.request_take_piece(i)
			return "%d pieces found" % service.found_count())
	console.register(&"hearthstar_reset", "Take every piece of the Hearthstar out of the museum",
		func(_args: PackedStringArray) -> String:
			if not Net.is_host():
				return "host only"
			service.host_reset()
			return "no pieces")
