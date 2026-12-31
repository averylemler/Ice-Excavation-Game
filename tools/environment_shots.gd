extends SceneTree
## Dev tool: pictures of the five environments' land, towns, lost cities and
## finds. Needs a display/GPU (or xvfb with a software driver).
##   godot --path . --fixed-fps 60 -s res://tools/environment_shots.gd -- /tmp/shots [ids] [sets]
## ids: comma list of blue,green,amber,red,pink. sets: comma list of
## land,town,city,finds. Both default to all.

var _steps: RefCounted = null  # kept here so it is not freed before it runs


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var out_dir: String = args[0] if args.size() > 0 else "user://screenshots"
	var ids: String = args[1] if args.size() > 1 else "blue,green,amber,red,pink"
	var sets: String = args[2] if args.size() > 2 else "land,town,city,finds"
	_steps = (load("res://tools/environment_shot_steps.gd") as GDScript).new()
	_steps.call_deferred("run", self, out_dir, ids.split(","), sets.split(","))
