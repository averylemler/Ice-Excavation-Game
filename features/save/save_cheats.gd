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
	console.register(&"save_delete", "Delete the save file (next launch starts fresh)",
		func(_args: PackedStringArray) -> String:
			SaveService.delete_save()
			return "save deleted")
