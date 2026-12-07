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
	console.register(&"steam_host", "Host a co-op game over Steam",
		func(_args: PackedStringArray) -> String:
			coop.request_host_steam()
			return coop.status if Net.steam.is_available() else Net.steam.unavailable_reason)
	console.register(&"steam_join", "steam_join <lobby id>: join a Steam lobby",
		func(args: PackedStringArray) -> String:
			if args.is_empty() or not args[0].is_valid_int():
				return "usage: steam_join <lobby id>"
			coop.request_join_steam(args[0].to_int())
			return coop.status)
	console.register(&"steam_friends", "List Steam friends hosting this game",
		func(_args: PackedStringArray) -> String:
			var lines: PackedStringArray = PackedStringArray()
			for game: Dictionary in Net.steam.get_friend_games():
				lines.append("%s  lobby %d" % [str(game["name"]), SteamLobby.as_int(game["lobby_id"])])
			return "\n".join(lines) if not lines.is_empty() else "no friends hosting")
