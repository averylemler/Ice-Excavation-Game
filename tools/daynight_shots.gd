extends SceneTree
## Dev tool: screenshots of the day and night cycle (noon, dusk, night and
## a night dig with a headlamp) from the camp. Needs a display/GPU.
##   godot --path . -s res://tools/daynight_shots.gd -- /tmp/shots
## (The steps live in daynight_shot_steps.gd because autoloads are not
## visible to the script passed with -s.)

var _steps: RefCounted = null  # kept here so it is not freed before it runs


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	_steps = (load("res://tools/daynight_shot_steps.gd") as GDScript).new()
	_steps.call_deferred("run", self, args[0] if args.size() > 0 else "user://screenshots")
