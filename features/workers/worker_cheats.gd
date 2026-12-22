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
	console.register(&"bear_role", "bear_role <bear 1..n> <idle|digger|hauler|operator|artist>",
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
	console.register(&"bear_haul_to", "bear_haul_to <bear 1..n> <shop|hopper number>: where a hauler brings its ice",
		func(args: PackedStringArray) -> String:
			if args.size() < 2:
				return "usage: bear_haul_to <bear> <shop|hopper number>"
			workers.request_haul_to(int(args[0]) - 1, int(args[1]))  # "shop" reads as 0: NO_HOPPER
			return "asked")
	console.register(&"bear_dig_find", "bear_dig_find <bear 1..n>: a digger bear digs out its find at once and waves at camp (host)",
		func(args: PackedStringArray) -> String:
			if not Net.is_host() or args.is_empty():
				return "host only; usage: bear_dig_find <bear>"
			var index: int = int(args[0]) - 1
			for i: int in 4000:
				var now: Dictionary = workers.diggers.job(index)
				if not now.is_empty() and (now["phase"] as int) == WorkerDiggers.Phase.WAVE:
					return "bear %d is waving at camp" % (index + 1)
				if not workers.diggers.host_tick(index, 1.0e6):
					return "no find to dig"
			return "still digging: %s" % WorkerDebug.find_line(workers, index))
	console.register(&"bear_guide", "bear_guide <bear 1..n>: a waving digger bear shows you the way (like E on it)",
		func(args: PackedStringArray) -> String:
			if args.is_empty():
				return "usage: bear_guide <bear>"
			workers.diggers.request_guide(int(args[0]) - 1)
			return "asked")
	console.register(&"bear_route", "bear_route <x> <z>: the path a bear would walk from the bear shop to there (m from the camp centre)",
		func(args: PackedStringArray) -> String:
			var terrain: PitTerrain = workers.terrain()
			if args.size() < 2 or terrain == null:
				return "usage: bear_route <x> <z>"
			var camp: Vector2 = GameSession.pit.config.camp_center
			var spot: Vector2 = camp + Vector2(float(args[0]), float(args[1]))
			var to: Vector3 = terrain.to_global(Vector3(spot.x, RobotBore.start_y(terrain, spot), spot.y))
			var ladders: Array[Dictionary] = GameSession.machines.ladders if GameSession.machines != null else ([] as Array[Dictionary])
			var path: Dictionary = workers.paths.find(workers.shop_world(), to, ladders)
			if not (path["found"] as bool):
				return "no way there through open air"
			var points: PackedVector3Array = path["points"]
			var climbs: Array = path["climbs"]
			return "%d points, %d ladders, %.1f s walk" % [points.size(), climbs.size(), WorkerHaul.path_seconds(workers.config, points)])
	console.register(&"bear_floors", "bear_floors <x> <z>: where a bear can stand in that column (floor and ceiling heights, m from the camp centre)",
		func(args: PackedStringArray) -> String:
			var terrain: PitTerrain = workers.terrain()
			if args.size() < 2 or terrain == null:
				return "usage: bear_floors <x> <z>"
			var camp: Vector2 = GameSession.pit.config.camp_center
			var spot: Vector2 = camp + Vector2(float(args[0]), float(args[1]))
			var at: Vector3 = terrain.to_global(Vector3(spot.x, 0.0, spot.y))
			var list: PackedFloat32Array = workers.paths.floors.floors_at(at, at.y - 1.0e3)
			var parts: PackedStringArray = []
			for k: int in list.size() / 2:
				parts.append("floor %.2f m, ceiling %s" % [list[k * 2], "sky" if list[k * 2 + 1] == INF else "%.2f m" % list[k * 2 + 1]])
			return "no floor" if parts.is_empty() else "; ".join(parts))

