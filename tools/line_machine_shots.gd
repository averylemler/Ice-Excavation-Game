extends SceneTree
## Dev tool: screenshots of the line machines (Belt Splitter, Storage Silo,
## Sorter, Ice Polisher), the bear artist, its sculptures, their boxes and
## the build menu. Needs a display/GPU:
##   xvfb-run godot --path . --rendering-driver opengl3 -s res://tools/line_machine_shots.gd -- /tmp/shots
## (The steps live in line_machine_shot_steps.gd because autoloads are not visible
## to the script passed with -s.)

var _steps: RefCounted = null  # kept here so it is not freed before it runs


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	_steps = (load("res://tools/line_machine_shot_steps.gd") as GDScript).new()
	_steps.call_deferred("run", self, args[0] if args.size() > 0 else "user://screenshots")
