extends SceneTree
## Dev tool: plays a new player's first minutes by itself, through the
## player's own eyes, for screenshots or a film of the guide (the bear, the
## next goal, first-time hints). Parts: "arrive", "dig", "sell", "find" and
## "night". Prints "FILM <seconds>" when the part starts and "CUT <seconds>"
## when it ends. Needs a display/GPU.
##   godot --path . --rendering-driver opengl3 --fixed-fps 60 -s res://tools/guide_shots.gd -- arrive /tmp/shots
##   godot --path . --rendering-driver opengl3 --write-movie /tmp/a.avi --fixed-fps 24 -s res://tools/guide_shots.gd -- arrive /tmp/shots 24
## (The steps live in guide_shot_steps.gd because autoloads are not visible to
## the script passed with -s.)

var _steps: RefCounted = null  # kept here so it is not freed before it runs


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	_steps = (load("res://tools/guide_shot_steps.gd") as GDScript).new()
	_steps.call_deferred("run", self, args[0] if args.size() > 0 else "arrive",
			args[1] if args.size() > 1 else "user://screenshots", args[2].to_float() if args.size() > 2 else 0.0)
