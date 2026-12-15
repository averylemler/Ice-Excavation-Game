extends SceneTree
## Dev tool: starts a fresh pit and saves screenshots of how far you can see
## down into it (from the surface, and from down a shaft), with no light,
## headlamp 1 and headlamp 2, to judge the pit's darkness.
##   godot --path . -s res://tools/pit_dark_look.gd -- /tmp/shots [prefix]
## (The steps live in pit_dark_look_steps.gd because autoloads such as
## GameSession are not visible to the script passed with -s.)

var _steps: RefCounted = null  # kept here so it is not freed before it runs


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var out_dir: String = args[0] if args.size() > 0 else "user://screenshots"
	var prefix: String = args[1] if args.size() > 1 else ""
	_steps = (load("res://tools/pit_dark_look_steps.gd") as GDScript).new()
	_steps.call_deferred("run", self, out_dir, prefix)
