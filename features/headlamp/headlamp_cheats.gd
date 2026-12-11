class_name HeadlampCheats
## Console commands for the headlamp. Registered by the level (PitSiteHazards).


## Adds this system's commands to the console.
static func register(console: CheatConsole, lamp: Headlamp) -> void:
	console.register(&"lamp", "lamp <0-2|auto>: force a headlamp level (auto = the team's upgrades)",
		func(args: PackedStringArray) -> String:
			if args.is_empty() or args[0] == "auto":
				lamp.forced_level = -1
			else:
				lamp.forced_level = maxi(0, args[0].to_int())
			return "headlamp level %d%s" % [lamp.level(), "" if lamp.forced_level < 0 else " (forced)"])
