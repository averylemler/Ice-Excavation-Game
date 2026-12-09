extends SceneTree
## Dev tool: digs a few holes of different depths in the open pit and saves
## screenshots of them, to judge the ice shading (depth, dimension).
##   godot --path . -s res://tools/ice_look.gd -- /tmp/shots [prefix] [perf]
## "perf" also prints frame times and triangle counts from inside the deepest hole.
## (The steps live in ice_look_steps.gd because autoloads such as
## GameSession are not visible to the script passed with -s.)

var _steps: RefCounted = null  # kept here so it is not freed before it runs


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var out_dir: String = args[0] if args.size() > 0 else "user://screenshots"
	var prefix: String = args[1] if args.size() > 1 else ""
	_steps = (load("res://tools/ice_look_steps.gd") as GDScript).new()
	_steps.call_deferred("run", self, out_dir, prefix)
