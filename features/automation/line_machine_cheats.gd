class_name LineMachineCheats
## Console commands for Belt Splitters, Sorters, Storage Silos, Ice Polishers
## and the bear artist's sculptures. Registered by the level (PitSiteAutomation).


## Adds the commands. get_placer returns the local player's AutomationPlacer (or null).
static func register(console: CheatConsole, service: LineMachineService, artist: WorkerArtist, get_placer: Callable) -> void:
	console.register(&"give_line_machines", "Own the Belt Splitter, Sorter, Storage Silo, Ice Polisher and Bear Artist for free (host)",
		func(_args: PackedStringArray) -> String:
			for kind: String in LineMachineList.TITLES:
				GameSession.upgrades.host_unlock(service.upgrade_of(kind))
			GameSession.upgrades.host_unlock(GameSession.workers.config.artist_upgrade)
			return "owned")
	console.register(&"machine_here", "machine_here <splitter|sorter|silo|polisher>: build one on the snow you look at, free (host)",
		func(args: PackedStringArray) -> String:
			var placer: AutomationPlacer = get_placer.call() as AutomationPlacer
			var kind: StringName = StringName(args[0]) if args.size() > 0 else &""
			if placer == null or not Net.is_host() or not AutomationKinds.LINE_KINDS.has(kind):
				return "host with a player only: machine_here <splitter|sorter|silo|polisher>"
			var hit: Dictionary = placer.aim()
			if hit.is_empty():
				return "look at the snow"
			service.host_build(AutomationKinds.LINE_KINDS[kind], hit["pos"] as Vector3, placer.global_rotation.y)
			return "built")
	console.register(&"machine_ice", "machine_ice <id> <litres> <layer 1..7> [block]: put ice into a line machine (host)",
		func(args: PackedStringArray) -> String:
			if not Net.is_host() or args.size() < 3:
				return "usage: machine_ice <id> <litres> <layer 1..7> [block]"
			var layer: int = clampi(int(args[2]) - 1, 0, IceLoad.layer_count() - 1)
			var litres: float = float(args[1])
			var raw: float = litres * GameSession.pit.config.layers[layer].value_multiplier
			var form: int = IceLoad.Form.BLOCK if args.size() > 3 else IceLoad.Form.LOOSE
			var m: Dictionary = service.machine(int(args[0]))
			if m.is_empty():
				return "no machine %s" % args[0]
			service.host_arrive(m["key"] as String, IceLoad.make(form, layer, litres, raw, raw))
			return "put in")
	console.register(&"sculpture_give", "A finished sculpture beside the first Ice Polisher (host)",
		func(_args: PackedStringArray) -> String:
			return "carved" if Net.is_host() and artist.host_give() else "host only, and build an Ice Polisher first (or the row is full)")
