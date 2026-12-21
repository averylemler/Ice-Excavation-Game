extends SceneTree
## Dev tool: loads the scripts named on the command line (or every script
## under res://features, res://levels and res://core) and quits, so parse and
## type errors show up in seconds without running a test.
##   godot --headless --path . -s res://tools/compile_check.gd -- [res://a.gd ...]


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var paths: PackedStringArray = OS.get_cmdline_user_args()
	if paths.is_empty():
		for dir: String in ["res://core", "res://features", "res://levels"]:
			_collect(dir, paths)
	var bad: int = 0
	for path: String in paths:
		var script: Script = load(path) as Script
		if script == null or not script.can_instantiate():
			bad += 1
			print("BROKEN ", path)
	print("checked %d scripts, %d broken" % [paths.size(), bad])
	quit(1 if bad > 0 else 0)


func _collect(dir: String, out: PackedStringArray) -> void:
	for file: String in ResourceLoader.list_directory(dir):
		if file.ends_with("/"):
			_collect(dir.path_join(file.trim_suffix("/")), out)
		elif file.ends_with(".gd"):
			out.append(dir.path_join(file))
