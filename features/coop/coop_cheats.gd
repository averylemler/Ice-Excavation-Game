class_name CoopCheats
## Console commands for co-op testing. Registered by the level.


## Adds this system's commands to the console.
static func register(console: CheatConsole, coop: CoopService) -> void:
	console.register(&"host", "Host a co-op game on this PC (LAN)",
		func(_args: PackedStringArray) -> String:
			coop.request_host()
			return coop.status)
	console.register(&"join", "join <address>: join a co-op game (e.g. join 127.0.0.1)",
		func(args: PackedStringArray) -> String:
			if args.is_empty():
				return "usage: join <address>"
			coop.request_join(args[0])
			return coop.status)
	console.register(&"leave", "Leave the co-op game",
		func(_args: PackedStringArray) -> String:
			coop.request_leave()
			return "left")
