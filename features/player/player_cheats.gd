class_name PlayerCheats
## Console commands for the local player. Registered by the level.


## Adds this system's commands to the console.
static func register(console: CheatConsole, get_player: Callable) -> void:
	console.register(&"noclip", "Toggle flying through everything",
		func(_args: PackedStringArray) -> String:
			var player: PlayerController = get_player.call()
			if player == null:
				return "no local player"
			player.noclip = not player.noclip
			return "noclip %s" % player.noclip)
	console.register(&"give_tool", "give_tool <id>: own a tool for free and hold it",
		func(args: PackedStringArray) -> String:
			var player: PlayerController = get_player.call()
			if player == null or args.is_empty():
				return "usage: give_tool <id>"
			var def: UpgradeDefinition = GameSession.upgrades.get_tool_upgrade(StringName(args[0]))
			if def != null:
				GameSession.upgrades.host_unlock(def.id)
			player.tool_user.equip(StringName(args[0]))
			return "holding %s" % player.tool_user.tool.id)
