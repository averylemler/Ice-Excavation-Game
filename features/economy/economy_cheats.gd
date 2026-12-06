class_name EconomyCheats
## Console commands for money. Registered by the level.


## Adds this system's commands to the console.
static func register(console: CheatConsole, economy: EconomyService) -> void:
	console.register(&"add_money", "add_money <amount>",
		func(args: PackedStringArray) -> String:
			if not Net.is_host():
				return "host only"
			economy.host_add_money(args[0].to_int() if args.size() > 0 else 1000, &"cheat")
			return "money now $%d" % economy.get_money())
