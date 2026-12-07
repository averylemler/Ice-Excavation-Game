extends SceneTree
## Two-game co-op smoke test on one machine (ENet over 127.0.0.1).
## Run tools/lan_test.sh, which starts a host and a client and compares them:
##   godot --headless --path . -s res://tools/lan_test.gd -- host
##   godot --headless --path . -s res://tools/lan_test.gd -- client
## (The steps live in lan_test_steps.gd because autoloads are not visible to
## the script passed with -s.)

var _steps: RefCounted = null  # kept here so it is not freed before it runs


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var role: String = args[0] if args.size() > 0 else "host"
	_steps = (load("res://tools/lan_test_steps.gd") as GDScript).new()
	_steps.call_deferred("run", self, role)
