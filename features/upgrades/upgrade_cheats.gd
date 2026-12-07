class_name UpgradeCheats
## Console commands for upgrades. Registered by the level.


## Adds this system's commands to the console.
static func register(console: CheatConsole, upgrades: UpgradeService) -> void:
	console.register(&"unlock_upgrade", "unlock_upgrade <id>: own an upgrade for free",
		func(args: PackedStringArray) -> String:
			if args.is_empty():
				return "usage: unlock_upgrade <id>"
			upgrades.host_unlock(StringName(args[0]))
			return "owned: %s" % upgrades.is_owned(StringName(args[0])))
	console.register(&"unlock_tools", "Own every tool (ladder and heat tools) for free",
		func(_args: PackedStringArray) -> String:
			for tool: ToolDefinition in ToolCatalog.get_all():
				var def: UpgradeDefinition = upgrades.get_tool_upgrade(tool.id)
				if def != null:
					upgrades.host_unlock(def.id)
			return "tools: %d" % upgrades.get_owned_tools().size())
