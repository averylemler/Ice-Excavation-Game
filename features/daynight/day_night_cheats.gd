class_name DayNightCheats
## Console commands for the day and night cycle. Registered by the level
## (PitSiteDebug).


## Adds this system's commands to the console.
static func register(console: CheatConsole, clock: DayNightService) -> void:
	console.register(&"time", "time <dawn|morning|noon|dusk|night|midnight|seconds>: jump to a time of today",
		func(args: PackedStringArray) -> String:
			if args.is_empty():
				return "it is %s on day %d (%s)" % [clock.clock_text(), clock.day(), "night" if clock.is_night() else "day"]
			var t: float = _named_time(clock, args[0])
			if t < 0.0:
				return "unknown time '%s'" % args[0]
			clock.request_set_time(t)
			return "time set to %.0f s after sunrise" % t)
	console.register(&"time_speed", "time_speed <x>: run the clock x times as fast (0 = stop, 1 = normal)",
		func(args: PackedStringArray) -> String:
			var x: float = args[0].to_float() if not args.is_empty() else 1.0
			clock.request_set_speed(x)
			return "clock speed x%.1f" % x)


# Seconds after sunrise for a named time, or a number of seconds; -1 if unknown.
static func _named_time(clock: DayNightService, word: String) -> float:
	var day: float = clock.config.day_seconds
	var night: float = clock.config.night_seconds
	match word:
		"dawn", "sunrise":
			return 0.0
		"morning":
			return day * 0.15
		"noon", "day":
			return day * 0.5
		"dusk", "sunset":
			return day - 20.0
		"night":
			return day + night * 0.25
		"midnight":
			return day + night * 0.5
	return word.to_float() if word.is_valid_float() else -1.0
