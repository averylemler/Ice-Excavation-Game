class_name RumorCheats
## Console commands for rumor letters. Registered by the pit level.


## Adds this system's commands to the console.
static func register(console: CheatConsole, rumors: RumorService) -> void:
	console.register(&"letter", "letter <id>: deliver a letter now (welcome, rumor_firn, rumor_glacier, rumor_blue, rumor_ancient, rumor_black, rumor_primordial, rumor_city)",
		func(args: PackedStringArray) -> String:
			if not Net.is_host() or args.is_empty():
				return "host only; usage letter rumor_city"
			return "delivered" if rumors.host_deliver(StringName(args[0])) else "no letter called %s" % args[0])
