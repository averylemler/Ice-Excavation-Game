extends SceneTree
## Dev tool for tools/build_windows.sh: writes the licence texts that must ship
## with the game (the Godot engine and the libraries inside it) to a file.
##   godot --headless --path . -s res://tools/write_licences.gd -- /path/to/file.txt


func _initialize() -> void:
	var lines: PackedStringArray = PackedStringArray(["This game is made with the Godot Engine.", "",
			Engine.get_license_text(), "", "== Libraries inside the engine ==", ""])
	for part: Dictionary in Engine.get_copyright_info():
		lines.append(str(part["name"]))
		for piece: Dictionary in part["parts"]:
			lines.append("  (c) %s\n  Licence: %s" % ["; ".join(piece["copyright"] as Array), piece["license"]])
		lines.append("")
	var texts: Dictionary = Engine.get_license_info()
	for name: String in texts:
		lines.append("== %s ==\n\n%s\n" % [name, texts[name]])
	var file: FileAccess = FileAccess.open(OS.get_cmdline_user_args()[0], FileAccess.WRITE)
	file.store_string("\n".join(lines))
	file.close()
	quit()
