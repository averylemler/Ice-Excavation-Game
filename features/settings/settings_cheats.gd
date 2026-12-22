class_name SettingsCheats
## Console commands for the player's settings. Registered by the pit level.


## Adds this system's commands to the console.
static func register(console: CheatConsole) -> void:
	console.register(&"graphics", "graphics <0|1|2>: Low, Medium or High graphics (to compare lag)",
		func(args: PackedStringArray) -> String:
			var settings: GameSettings = GameSettings.current()
			if not args.is_empty():
				settings.set_quality(args[0].to_int())
			return "graphics: %s" % settings.preset().display_name)
	console.register(&"volume", "volume <0-100>: master volume in percent",
		func(args: PackedStringArray) -> String:
			var settings: GameSettings = GameSettings.current()
			if not args.is_empty():
				settings.set_volume(args[0].to_float() / 100.0)
			return "volume %.0f %%" % (settings.volume * 100.0))
	console.register(&"control_tips", "Show or hide the control tips bottom left",
		func(_args: PackedStringArray) -> String:
			var settings: GameSettings = GameSettings.current()
			settings.set_control_tips(not settings.control_tips)
			return "control tips %s" % ("on" if settings.control_tips else "off"))
	console.register(&"ice_unit", "ice_unit <lbs|kg>: show ice in pounds or kilograms",
		func(args: PackedStringArray) -> String:
			var settings: GameSettings = GameSettings.current()
			if not args.is_empty():
				settings.set_weight_unit(IceWeight.KG if args[0].to_lower().begins_with("k") else IceWeight.LBS)
			return "ice shown in %s (a 240 L pack is %s)" % [IceWeight.unit_name(), IceWeight.text(240.0)])
