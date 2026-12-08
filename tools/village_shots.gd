extends SceneTree
## Dev tool: screenshots of the polar bear's stand, the igloo village (built
## in every ice colour) and the owl's museum. Needs a display/GPU.
##   godot --path . --rendering-driver opengl3 -s res://tools/village_shots.gd -- /tmp/shots
## (The steps live in village_shot_steps.gd because autoloads are not
## visible to the script passed with -s.)

var _steps: RefCounted = null  # kept here so it is not freed before it runs


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var out_dir: String = args[0] if args.size() > 0 else "user://screenshots"
	_steps = (load("res://tools/village_shot_steps.gd") as GDScript).new()
	_steps.call_deferred("run", self, out_dir)
