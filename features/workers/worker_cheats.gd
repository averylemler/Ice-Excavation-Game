class_name WorkerCheats
## Console commands for bear workers and depth milestones. Registered by the
## level (PitSiteAutomation).


## Adds this system's commands to the console.
static func register(console: CheatConsole, workers: WorkerService, milestones: MilestoneService) -> void:
	console.register(&"bear_hire", "Hire a bear for free (host; builds the igloos it needs)",
		func(_args: PackedStringArray) -> String:
			if not Net.is_host():
				return "host only"
			var village: VillageService = GameSession.village
			while village != null and not workers.hire_unlocked() and not village.waits_for_deeper_ice() and not village.is_complete():
				village.host_add_sale(village.needed(), 1)  # Firn ice: Snowpack only builds 2
			GameSession.economy.host_add_money(workers.next_cost(), &"cheat")
			workers.request_hire()
			return "bears: %d" % workers.bears.size())
	console.register(&"bear_role", "bear_role <bear 1..n> <idle|digger|hauler|operator>",
		func(args: PackedStringArray) -> String:
			if args.size() < 2:
				return "usage: bear_role <bear> <role>"
			var role: int = ["idle", "digger", "hauler", "operator", "artist"].find(args[1].to_lower())
			if role < 0:
				return "unknown role"
			workers.request_assign(int(args[0]) - 1, role)
			return "asked")
	console.register(&"bear_payday", "Pay every bear now (host)",
		func(_args: PackedStringArray) -> String:
			if not Net.is_host():
				return "host only"
			workers.day_left = 0.0
			return "pay day next frame")
	console.register(&"depth_reach", "depth_reach <m>: as if the team had dug that deep (host; unlocks milestones)",
		func(args: PackedStringArray) -> String:
			if not Net.is_host():
				return "host only"
			milestones.host_reach(float(args[0]) if args.size() > 0 else 50.0)
			return "dug %.1f m, %d milestones" % [milestones.depth_reached(), milestones.reached])
	console.register(&"bear_mark", "bear_mark <x> <z>: mark a dig spot for a digger bear, m from the camp centre (on the ice there)",
		func(args: PackedStringArray) -> String:
			var terrain: PitTerrain = workers.terrain()
			if args.size() < 2 or terrain == null:
				return "usage: bear_mark <x> <z>"
			var camp: Vector2 = GameSession.pit.config.camp_center
			var spot: Vector2 = camp + Vector2(float(args[0]), float(args[1]))
			workers.marks.request_mark(terrain.to_global(Vector3(spot.x, RobotBore.start_y(terrain, spot), spot.y)))
			return "marks: %d" % workers.marks.count())
	console.register(&"bear_haul_to", "bear_haul_to <bear 1..n> <shop|hopper>: where a hauler brings its ice",
		func(args: PackedStringArray) -> String:
			if args.size() < 2:
				return "usage: bear_haul_to <bear> <shop|hopper>"
			workers.request_haul_to(int(args[0]) - 1, args[1].to_lower() == "hopper")
			return "asked")
	console.register(&"bear_route", "bear_route <x> <z>: the route a hauler would walk from the bear shop to there, m from the camp centre",
		func(args: PackedStringArray) -> String:
			var terrain: PitTerrain = workers.terrain()
			if args.size() < 2 or terrain == null:
				return "usage: bear_route <x> <z>"
			var camp: Vector2 = GameSession.pit.config.camp_center
			var spot: Vector2 = camp + Vector2(float(args[0]), float(args[1]))
			var goal: Vector3 = terrain.to_global(Vector3(spot.x, RobotBore.start_y(terrain, spot), spot.y))
			var path: PackedVector3Array = workers.haulers.route(workers.shop_world(), goal, 0.5)
			return "%d corners, %.1f m, %d squares searched: %s" % [path.size() - 2, WorkerPath.length(path),
				workers.haulers.last_path_cells, path])
