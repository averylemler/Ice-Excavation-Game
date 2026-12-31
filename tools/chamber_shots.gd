extends SceneTree
## Dev tool: screenshots of the giant's chamber under the pit with each of the
## life-size giant finds in it (from the drop, from the floor, and from its nose).
## Needs a display/GPU.
##   godot --path . --rendering-driver opengl3 -s res://tools/chamber_shots.gd -- /tmp/shots [id ...]
## (The steps live in chamber_shot_steps.gd because autoloads are not visible
## to the script passed with -s.)

var _steps: RefCounted = null  # kept here so it is not freed before it runs


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var out_dir: String = args[0] if args.size() > 0 else "user://screenshots"
	_steps = (load("res://tools/chamber_shot_steps.gd") as GDScript).new()
	_steps.call_deferred("run", self, out_dir, args.slice(1))
