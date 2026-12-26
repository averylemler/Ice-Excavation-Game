class_name SaveCheats
## Console commands for saving. Registered by the level.


## Adds this system's commands to the console.
static func register(console: CheatConsole) -> void:
	console.register(&"save_now", "Save immediately",
		func(_args: PackedStringArray) -> String:
			return "saved" if SaveService.save_now() else "save failed (see log)")
	console.register(&"save_dump", "Print the current save data as text",
		func(_args: PackedStringArray) -> String:
			return SaveService.dump_text())
	console.register(&"save_delete", "Drop the save and its backups (next launch starts fresh; kept as an old pit)",
		func(_args: PackedStringArray) -> String:
			SaveService.delete_save()
			return "save deleted")
	console.register(&"save_backups", "List the save's backups",
		func(_args: PackedStringArray) -> String:
			var lines: PackedStringArray = PackedStringArray()
			for b: Dictionary in SaveService.backups():
				lines.append("%s  %s  $%d" % [(b["path"] as String).get_file(), b["saved_at"], b["money"]])
			return "\n".join(lines) if not lines.is_empty() else "no backups")
	console.register(&"save_break", "Ruin the save file on purpose (next load must use a backup)",
		func(_args: PackedStringArray) -> String:
			SaveService.save_now()
			SaveService.hold_saves(true)  # or quitting would mend it
			var file: FileAccess = FileAccess.open(SaveService.save_path(), FileAccess.WRITE)
			file.store_string("broken")
			file.close()
			return "save ruined; quit and continue to test the backup")
