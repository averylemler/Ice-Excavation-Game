class_name ColdCheats
## Console commands for the deep cold. Registered by the level (PitSiteHazards).


## Adds this system's commands to the console.
static func register(console: CheatConsole, meter: ColdMeter) -> void:
	console.register(&"warmth", "warmth <0-100>: set your warmth",
		func(args: PackedStringArray) -> String:
			meter.set_warmth(args[0].to_float() if not args.is_empty() else meter.config.max_warmth)
			return "warmth %.0f" % meter.warmth)
	console.register(&"cold_off", "No cold (on/off)",
		func(_args: PackedStringArray) -> String:
			meter.disabled = not meter.disabled
			return "cold off" if meter.disabled else "cold on")
