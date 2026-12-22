extends SceneTree
## Dev tool: screenshots of a cave-in from start to game over ("cave") or of
## Bearville's lampposts and posters ("town"). Needs a display/GPU.
##   godot --path . --rendering-driver opengl3 -s res://tools/cave_in_shots.gd -- /tmp/shots cave
## (The steps live in cave_in_shot_steps.gd because autoloads are not visible
## to the script passed with -s.)

var _steps: RefCounted = null  # kept here so it is not freed before it runs


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	_steps = (load("res://tools/cave_in_shot_steps.gd") as GDScript).new()
	_steps.call_deferred("run", self, args[0] if args.size() > 0 else "user://screenshots",
			args[1] if args.size() > 1 else "cave")
