class_name ProgressionCheats
## Console commands for levels. Registered by the level.


## Adds this system's commands to the console.
static func register(console: CheatConsole, progression: ProgressionService) -> void:
	console.register(&"unlock_all_levels", "Unlock every level (and fill the compendium)",
		func(_args: PackedStringArray) -> String:
			if not Net.is_host():
				return "host only"
			progression.host_unlock_all()
			return "all %d levels unlocked" % progression.get_level_count())
	console.register(&"level", "level <number>: jump to a level (1 = first)",
		func(args: PackedStringArray) -> String:
			if args.is_empty():
				return "usage: level <number>"
			progression.request_start_level(args[0].to_int() - 1)
			return "now on level %d (%s)" % [progression.current_index + 1, progression.current_definition().display_name])
	console.register(&"next_dig", "Start the next dig (same as the Dig menu button)",
		func(_args: PackedStringArray) -> String:
			var next: int = progression.next_index()
			if next < 0:
				return "next dig is locked (free the current find first)"
			progression.request_start_level(next)
			return "now digging %s" % progression.current_definition().display_name)
