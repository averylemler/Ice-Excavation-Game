extends SceneTree
## Dev tool: loads the open pit, carves a little, and saves screenshots to
## user://screenshots/ (or the folder given after --). Needs a display/GPU.
##   godot --path . --rendering-driver opengl3 -s res://tools/screenshot.gd -- /tmp/shots [gallery | tunnel [blend] [passes]]
## (The steps live in screenshot_steps.gd because autoloads such as
## GameSession are not visible to the script passed with -s.)


var _steps: RefCounted = null  # kept here so it is not freed before it runs


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var out_dir: String = args[0] if args.size() > 0 else "user://screenshots"
	var mode: String = args[1] if args.size() > 1 else ""
	if mode == "tunnel":
		_steps = (load("res://tools/screenshot_tunnel.gd") as GDScript).new()
		_steps.call_deferred("run", self, out_dir, args[2].to_float() if args.size() > 2 else -1.0,
				args[3].to_int() if args.size() > 3 else 0)
		return
	_steps = (load("res://tools/screenshot_steps.gd") as GDScript).new()
	_steps.call_deferred("run_gallery" if mode == "gallery" else "run", self, out_dir)
