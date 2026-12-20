class_name AutomationCheats
## Console commands for Ice Robots, the Hopper and the conveyor line.
## Registered by the level (PitSiteAutomation).


## Adds this system's commands to the console. get_placer returns the local
## player's AutomationPlacer (or null).
static func register(console: CheatConsole, robots: RobotService, hopper: HopperService,
		conveyor: ConveyorService, get_placer: Callable) -> void:
	console.register(&"give_automation", "Own the Ice Robots, Hopper and Conveyor Belts for free (host)",
		func(_args: PackedStringArray) -> String:
			for id: StringName in robots.config.robot_upgrades + [robots.config.hopper_upgrade, robots.config.line_upgrade]:
				GameSession.upgrades.host_unlock(id)
			return "robots allowed: %d, hopper %s, line %s" % [robots.robot_limit(), hopper.has_hopper(), conveyor.has_line()])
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
	console.register(&"hopper_here", "Stand the Hopper on the snow you look at (same as V)",
		func(_args: PackedStringArray) -> String:
			var placer: AutomationPlacer = get_placer.call() as AutomationPlacer
			if placer == null:
				return "no player"
			placer.place_yard_machine(false)
			return "hopper placed: %s" % hopper.placed)
	console.register(&"hopper_take", "Fill your pack from the Hopper (same as E on it)",
		func(_args: PackedStringArray) -> String:
			hopper.request_take()
			return "hopper holds %.0f L" % hopper.litres)
	console.register(&"belts_clear", "Pick up every conveyor belt (host)",
		func(_args: PackedStringArray) -> String:
			for i: int in conveyor.belts.size():
				conveyor.request_remove_belt(0)
			return "belts cleared")
	console.register(&"line_status", "Is the conveyor line connected from the hopper to the Block Compactor or the shop?",
		func(_args: PackedStringArray) -> String:
			return "%s to the %s, %d belts in the line, %.1f m; blocks to the shop: %s" % [
				"connected" if conveyor.is_connected_to(hopper) else "NOT connected",
				"shop" if conveyor.line["to_store"] else "compactor",
				(conveyor.line["belts"] as Array).size(), conveyor.line["length"], conveyor.blocks_ride_to_store()])
