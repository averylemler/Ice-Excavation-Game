class_name SpeedCheats
## Console command and F3 panel of the speed test. Registered by the pit level.


## Adds this system's command and panel.
static func register(overlay: DebugOverlay, console: CheatConsole) -> void:
	overlay.register_panel("Speed test", debug_lines)
	console.register(&"speed_test", "Measure this computer: plays 6 places by itself for about 2 minutes (your pit is saved first)",
		func(_args: PackedStringArray) -> String:
			return SpeedTestScreen.start(console.get_tree()))


## Lines for the debug overlay: what the test aims at.
static func debug_lines() -> PackedStringArray:
	var target: SpeedTarget = load(SpeedRunner.TARGET_PATH) as SpeedTarget
	return PackedStringArray([
		"type speed_test in the ~ console; target: %s" % target.computer,
	])
