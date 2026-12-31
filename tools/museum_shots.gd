extends SceneTree
## Dev tool: screenshots of the walk-in museum (outside, the main hall, the
## tables, the giant finds hall) and of two expedition sites' skies.
## Needs a display/GPU.
##   godot --path . --rendering-driver opengl3 -s res://tools/museum_shots.gd -- /tmp/shots
## Add "museum" after the folder to skip the second expedition's sky, or
## "sites=2,3" for only the museum's colours on those expeditions.
## (The steps live in museum_shot_steps.gd because autoloads are not visible
## to the script passed with -s.)

var _steps: RefCounted = null  # kept here so it is not freed before it runs


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var out_dir: String = args[0] if args.size() > 0 else "user://screenshots"
	_steps = (load("res://tools/museum_shot_steps.gd") as GDScript).new()
	_steps.call_deferred("run", self, out_dir)
