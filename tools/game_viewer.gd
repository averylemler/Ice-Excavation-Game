extends SceneTree
## Dev tool: builds the game viewer, one web page to browse the tech tree,
## finds, prices and depths, with a list of gaps to look at. Everything on it
## is read from data/ when this runs, so run it again after a data change:
##   xvfb-run godot --path . --rendering-driver opengl3 -s res://tools/game_viewer.gd -- /tmp/viewer.html [version]
## With --headless instead of a display it works too, without pictures of the finds.
## (The steps live in game_viewer/game_viewer_steps.gd because autoloads are
## not visible to the script passed with -s.)

var _steps: RefCounted = null  # kept here so it is not freed before it runs


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	_steps = (load("res://tools/game_viewer/game_viewer_steps.gd") as GDScript).new()
	_steps.call_deferred("run", self, args[0] if args.size() > 0 else "user://game_viewer.html",
			args[1] if args.size() > 1 else "")
