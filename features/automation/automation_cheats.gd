class_name AutomationCheats
## Console commands for Ice Robots, Hoppers, Block Compactors, Trading
## Chutes and the conveyor lines.
## Registered by the level (PitSiteAutomation).


## Adds this system's commands to the console. get_placer returns the local
## player's AutomationPlacer (or null).
static func register(console: CheatConsole, robots: RobotService, hopper: HopperService,
		conveyor: ConveyorService, get_placer: Callable) -> void:
	console.register(&"give_automation", "Own the Ice Robots, Hopper, Conveyor Belts and Trading Chute for free (host)",
		func(_args: PackedStringArray) -> String:
			var config: AutomationConfig = robots.config
			for id: StringName in config.robot_upgrades + [config.hopper_upgrade, config.line_upgrade, config.chute_upgrade]:
				GameSession.upgrades.host_unlock(id)
			return "robots allowed: %d, hopper %s, line %s, chute %s" % [robots.robot_limit(), hopper.has_hopper(),
				conveyor.has_line(), conveyor.has_chute()])
	console.register(&"robot_here", "Put an Ice Robot on the ice you look at (same as G)",
		func(_args: PackedStringArray) -> String:
			var placer: AutomationPlacer = get_placer.call() as AutomationPlacer
			if placer == null:
				return "no player"
			placer.place_robot()
			return "robots: %d" % robots.robots.size())
	console.register(&"robot_dig", "robot_dig <bites>: every robot digs that many bites now (host)",
		func(args: PackedStringArray) -> String:
			if not Net.is_host():
				return "host only"
			robots.host_dig_now(int(args[0]) if args.size() > 0 else 20)
			return "depths: %s" % ", ".join(range(robots.robots.size()).map(
				func(i: int) -> String: return "%.1f m" % robots.robot_depth(i))))
	console.register(&"robot_speed", "robot_speed <x>: robots dig x times faster (1 = normal)",
		func(args: PackedStringArray) -> String:
			robots.speed_multiplier = float(args[0]) if args.size() > 0 else 1.0
			return "robot speed x%.1f" % robots.speed_multiplier)
	console.register(&"hopper_here", "Build a Hopper on the snow you look at, free and at once (host)",
		func(_args: PackedStringArray) -> String: return _build_here(get_placer, func(at: Vector3, yaw: float) -> void:
			hopper.host_build(at, yaw)))
	console.register(&"compactor_here", "Build a Block Compactor on the snow you look at, free and at once (host)",
		func(_args: PackedStringArray) -> String: return _build_here(get_placer, func(at: Vector3, yaw: float) -> void:
			conveyor.host_build_compactor(at, yaw)))
	console.register(&"chute_here", "Build a Trading Chute on the snow you look at, free and at once (host)",
		func(_args: PackedStringArray) -> String: return _build_here(get_placer, func(at: Vector3, yaw: float) -> void:
			conveyor.host_build_chute(at, yaw)))
	console.register(&"hopper_rename", "hopper_rename <hopper number> <name...>: call a hopper something else (no name: its number again)",
		func(args: PackedStringArray) -> String:
			if args.is_empty() or hopper.index_of(int(args[0])) < 0:
				return "usage: hopper_rename <hopper number> <name...>"
			hopper.names.request_rename(int(args[0]), " ".join(args.slice(1)))
			return "asked")
	console.register(&"hopper_take", "Fill your pack from the first Hopper (same as E on it)",
		func(_args: PackedStringArray) -> String:
			if hopper.hoppers.is_empty():
				return "no hopper built"
			hopper.request_take(hopper.hoppers[0]["id"] as int)
			return "hopper holds %.0f L" % hopper.litres)
	console.register(&"belts_clear", "Take down every built conveyor belt (host)",
		func(_args: PackedStringArray) -> String:
			for i: int in conveyor.belts.size():
				conveyor.request_remove_belt(0)
			return "belts cleared")
	console.register(&"line_status", "Every conveyor line: where it starts, where it ends, how long it is",
		func(_args: PackedStringArray) -> String:
			var parts: PackedStringArray = []
			for line: Dictionary in conveyor.lines:
				parts.append("%s -> %s (%d belts, %.1f m)" % [line["source"],
					line["sink"] if line["connected"] else "NOT connected", (line["belts"] as Array).size(), line["length"]])
			return "no lines (build a hopper or compactor)" if parts.is_empty() else "; ".join(parts))


# Builds a machine where the local player looks (host cheat).
static func _build_here(get_placer: Callable, build: Callable) -> String:
	var placer: AutomationPlacer = get_placer.call() as AutomationPlacer
	if placer == null or not Net.is_host():
		return "host with a player only"
	var hit: Dictionary = placer.aim()
	if hit.is_empty():
		return "look at the snow"
	build.call(hit["pos"], placer.global_rotation.y)
	return "built at %s" % (hit["pos"] as Vector3).snapped(Vector3.ONE * 0.1)
