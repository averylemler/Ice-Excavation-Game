class_name BlueprintCheats
## Console commands for blueprints. Registered by the level (PitSiteAutomation).


## Adds this system's commands to the console.
static func register(console: CheatConsole, blueprints: BlueprintService) -> void:
	console.register(&"blueprints_build", "Build every blueprint now, without ice (host)",
		func(_args: PackedStringArray) -> String:
			if not Net.is_host():
				return "host only"
			return "built %d blueprints" % blueprints.host_finish_all())
	console.register(&"blueprints_fill", "Pour your pack into the newest blueprint (same as E on it)",
		func(_args: PackedStringArray) -> String:
			if blueprints.blueprints.is_empty():
				return "no blueprints"
			var bp: Dictionary = blueprints.blueprints[blueprints.blueprints.size() - 1]
			blueprints.request_fill(bp["id"] as int)
			return "filling blueprint #%d (%s)" % [bp["id"], bp["kind"]])
	console.register(&"blueprints_cancel", "Cancel every blueprint (money and ice back)",
		func(_args: PackedStringArray) -> String:
			var ids: Array[int] = []
			for bp: Dictionary in blueprints.blueprints:
				ids.append(bp["id"])
			for id: int in ids:
				blueprints.request_cancel(id)
			return "cancelled %d blueprints" % ids.size())
	console.register(&"blueprint_prices", "What the next of each kind costs",
		func(_args: PackedStringArray) -> String:
			return "\n".join(blueprints.debug_lines()))
