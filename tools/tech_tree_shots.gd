extends SceneTree
## Dev tool: screenshots of the shop's tech tree, one per category, with a
## few upgrades bought so every card state shows. Needs a display/GPU:
##   godot --path . --rendering-driver opengl3 -s res://tools/tech_tree_shots.gd -- /tmp/shots
## (The steps live in tech_tree_shot_steps.gd because autoloads are not
## visible to the script passed with -s.)

var _steps: RefCounted = null  # kept here so it is not freed before it runs


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	_steps = (load("res://tools/tech_tree_shot_steps.gd") as GDScript).new()
	_steps.call_deferred("run", self, args[0] if args.size() > 0 else "user://screenshots")
