extends SceneTree
## Dev tool: renders the UI icons in assets/ui/icons/ from the game's own
## models (tools, build menu, bear jobs, HUD). Needs a display/GPU:
##   xvfb-run godot --path . --rendering-driver opengl3 -s res://tools/make_icons.gd
## (The steps live in make_icons_steps.gd because autoloads are not visible
## to the script passed with -s.)

var _steps: RefCounted = null  # kept here so it is not freed before it runs


func _initialize() -> void:
	_steps = (load("res://tools/make_icons_steps.gd") as GDScript).new()
	_steps.call_deferred("run", self)
