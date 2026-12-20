extends SceneTree
## Dev tool: screenshots of hauler bears (BUGS B-028): a hauler climbing a
## bear ladder down to a digger, one carrying ice back to the bear shop, a
## dig mark, and the bear list's "Ice to" switch. Needs a display/GPU.
##   godot --path . --rendering-driver opengl3 -s res://tools/hauler_shots.gd -- /tmp/shots
## (The steps live in hauler_shot_steps.gd because autoloads are not visible
## to the script passed with -s.)

var _steps: RefCounted = null  # kept here so it is not freed before it runs


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	_steps = (load("res://tools/hauler_shot_steps.gd") as GDScript).new()
	_steps.call_deferred("run", self, args[0] if args.size() > 0 else "user://screenshots")
