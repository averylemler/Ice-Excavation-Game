class_name SurvivalCheats
## Console commands for dying and sleeping. Registered by the level
## (PitSiteSurvival).


## Adds this system's commands to the console.
static func register(console: CheatConsole, death: PlayerDeath, sleep: SleepService, view: SleepView) -> void:
	console.register(&"die", "die <cold|crushed|suffocated>: die now (the game-over screen)",
		func(args: PackedStringArray) -> String:
			var cause: StringName = StringName(args[0]) if not args.is_empty() else &"cold"
			death.die(cause)
			return "died (%s)" % cause)
	console.register(&"sleep", "Get into the sleeping bag from anywhere (night only; try 'time night' first)",
		func(_args: PackedStringArray) -> String:
			if not sleep.can_sleep():
				return "too early to sleep (it's day)"
			view.sleep_now()
			return "going to sleep")
	console.register(&"wake", "Get out of the sleeping bag",
		func(_args: PackedStringArray) -> String:
			sleep.request_sleep(false)
			return "awake")
