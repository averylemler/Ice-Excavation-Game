extends SceneTree
## Dev tool: screenshots of the tool rack (tools hanging beside the shop,
## the rack screen) and of a sawn grid (Avery's pattern, cleared). Needs a
## display/GPU.
##   godot --path . --rendering-driver opengl3 -s res://tools/tool_rack_shots.gd -- /tmp/shots
## (The steps live in tool_rack_shot_steps.gd because autoloads are not
## visible to the script passed with -s.)

var _steps: RefCounted = null  # kept here so it is not freed before it runs


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	_steps = (load("res://tools/tool_rack_shot_steps.gd") as GDScript).new()
	_steps.call_deferred("run", self, args[0] if args.size() > 0 else "user://screenshots")
