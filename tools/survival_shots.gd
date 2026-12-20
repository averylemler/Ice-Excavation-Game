extends SceneTree
## Dev tool: screenshots of the sleeping bag in the tent, the sleep screen
## and the game-over card. Needs a display/GPU.
##   godot --path . -s res://tools/survival_shots.gd -- /tmp/shots
## (The steps live in survival_shot_steps.gd because autoloads are not
## visible to the script passed with -s.)

var _steps: RefCounted = null  # kept here so it is not freed before it runs


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	_steps = (load("res://tools/survival_shot_steps.gd") as GDScript).new()
	_steps.call_deferred("run", self, args[0] if args.size() > 0 else "user://screenshots")
