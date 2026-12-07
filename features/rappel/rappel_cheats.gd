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
	console.register(&"rope_here", "Hang a rope over the edge in front of you (same as H)",
		func(_args: PackedStringArray) -> String:
			var placer: RappelPlacer = get_placer.call() as RappelPlacer
			if placer == null:
				return "no local player"
			return "asked for a rope at %s" % placer.place().snapped(Vector3.ONE * 0.1))
	console.register(&"ropes_clear", "Pull up every rope",
		func(_args: PackedStringArray) -> String:
			for i: int in range(rappel.ropes.size() - 1, -1, -1):
				rappel.request_remove_rope(i)
			return "ropes removed")
