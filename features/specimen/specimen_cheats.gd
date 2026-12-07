class_name SpecimenCheats
## Console commands for the specimen. Registered by the level.

const REVEAL_RADIUS: float = 0.06


## Adds this system's commands to the console.
static func register(console: CheatConsole, service: SpecimenService, ice: IceService) -> void:
	console.register(&"specimen_reveal", "specimen_reveal <percent>: carve ice off the specimen until that exposed",
		func(args: PackedStringArray) -> String:
			if not Net.is_host():
				return "host only"
			if service.specimen == null:
				return "no find uncovered yet (pit: use pit_goto_find first)"
			var target: float = (args[0].to_float() if args.size() > 0 else 90.0) / 100.0
			var probes: PackedVector3Array = service.specimen.probe_positions_block()
			var seed: int = 900000
			for p: Vector3 in probes:
				if service.specimen.get_exposure() >= target:
					break
				var radius: float = maxf(REVEAL_RADIUS, ice.block.cell_size() * 1.5)
				ice.host_carve_exact(CarveOp.create(p, radius, 0.1, seed, 0.0, 0.0))
				seed += 1
			return "exposure now %.1f %%" % service.get_exposure_percent())
	console.register(&"specimen_points", "specimen_points on|off: show exposure sample points (red buried, green exposed)",
		func(args: PackedStringArray) -> String:
			var on: bool = args.size() == 0 or args[0] != "off"
			for find: Specimen in service.finds:
				find.set_debug_points_visible(on)
			return "points %s" % ("on" if on else "off"))
