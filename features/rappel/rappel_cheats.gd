class_name RappelCheats
## Console commands for rappel ropes. Registered by the pit level.


## Adds this system's commands to the console.
static func register(console: CheatConsole, rappel: RappelService, upgrades: UpgradeService,
		get_placer: Callable) -> void:
	console.register(&"give_hooks", "Own the rappel hooks (H hangs a rope over the edge in front of you)",
		func(_args: PackedStringArray) -> String:
			if not Net.is_host():
				return "host only"
			upgrades.host_unlock(rappel.config.upgrade)
			return "rappel hooks unlocked")
	console.register(&"rope_here", "Start placing a rope (same as H; blueprints_build builds it without ice)",
		func(_args: PackedStringArray) -> String:
			var placer: BlueprintPlacer = get_placer.call() as BlueprintPlacer
			if placer == null:
				return "no local player"
			placer.start(&"rappel_rope")
			return "placing: click past an edge")
	console.register(&"ropes_clear", "Pull up every rope",
		func(_args: PackedStringArray) -> String:
			for i: int in range(rappel.ropes.size() - 1, -1, -1):
				rappel.request_remove_rope(i)
			return "ropes removed")
