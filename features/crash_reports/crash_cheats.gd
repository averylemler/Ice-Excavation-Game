class_name CrashCheats
## Console commands and the F3 panel for crash reports. Registered by the level.


## Adds this system's panel and commands.
static func register(overlay: DebugOverlay, console: CheatConsole) -> void:
	overlay.register_panel("Crash logs", CrashReports.debug_lines)
	console.register(&"crash_report", "Print what a crash report would say about this PC",
		func(_args: PackedStringArray) -> String:
			return CrashReports.system_text())
	console.register(&"crash_folder", "Open the folder with saves, logs and crash reports",
		func(_args: PackedStringArray) -> String:
			CrashReports.open_folder()
			return "opened")
