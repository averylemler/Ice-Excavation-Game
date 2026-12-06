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
