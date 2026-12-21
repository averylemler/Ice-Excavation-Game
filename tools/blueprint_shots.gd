extends SceneTree
## Dev tool: screenshots of building from blueprints: the shop on the pit's
## edge beside Bearville, glowing blueprints filling in from the bottom, and
## two conveyor systems ending at a Trading Chute. Needs a display/GPU:
##   xvfb-run godot --path . --rendering-driver opengl3 -s res://tools/blueprint_shots.gd -- /tmp/shots
## (The steps live in blueprint_shot_steps.gd because autoloads are not visible
## to the script passed with -s.)

var _steps: RefCounted = null  # kept here so it is not freed before it runs


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	_steps = (load("res://tools/blueprint_shot_steps.gd") as GDScript).new()
	_steps.call_deferred("run", self, args[0] if args.size() > 0 else "user://screenshots")
