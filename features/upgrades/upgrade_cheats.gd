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
	console.register(&"unlock_category", "unlock_category <id>: own every upgrade in one tech tree category (tools, pack, skills, automation, ...)",
		func(args: PackedStringArray) -> String:
			if args.is_empty():
				return "usage: unlock_category <id>"
			var defs: Array[UpgradeDefinition] = upgrades.get_category_definitions(StringName(args[0]))
			for def: UpgradeDefinition in defs:
				upgrades.host_unlock(def.id)
			return "%s: %d upgrades owned" % [args[0], defs.size()])
	console.register(&"unlock_all_upgrades", "Own every shop upgrade for free (to see every visible upgrade at once)",
		func(_args: PackedStringArray) -> String:
			var defs: Array[UpgradeDefinition] = upgrades.get_all_definitions()
			for def: UpgradeDefinition in defs:
				upgrades.host_unlock(def.id)
			return "%d upgrades owned" % defs.size())
