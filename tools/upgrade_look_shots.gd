extends SceneTree
## Dev tool: screenshots of the things upgrades change in the world (museum
## glass cases and owl, Bearville, the bear's stand, camp lampposts, hole
## covers, a bridge, decor), before and after every upgrade is owned.
## Needs a display/GPU.
##   godot --path . --rendering-driver opengl3 -s res://tools/upgrade_look_shots.gd -- /tmp/shots [only]
## `only` (optional) takes just the shots whose name contains it.
## (The steps live in upgrade_look_shot_steps.gd because autoloads are not
## visible to the script passed with -s.)

var _steps: RefCounted = null  # kept here so it is not freed before it runs


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var out_dir: String = args[0] if args.size() > 0 else "user://screenshots"
	var only: String = args[1] if args.size() > 1 else ""
	_steps = (load("res://tools/upgrade_look_shot_steps.gd") as GDScript).new()
	_steps.call_deferred("run", self, out_dir, only)
