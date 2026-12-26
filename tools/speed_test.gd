extends SceneTree
## Dev tool: the speed test from the command line (features/speed_test).
##   godot --headless --path . -s res://tools/speed_test.gd -- [out=file.json] [version=name] [only=digging,find] [pictures=folder]
## Without --headless it opens a window and also measures drawing.
## tools/speed_test.sh runs both and adds them to docs/speed/history.json.
## (The steps are in speed_test_steps.gd because autoloads are not visible to
## the script passed with -s.)

var _steps: RefCounted = null  # kept here so it is not freed before it runs


func _initialize() -> void:
	_steps = (load("res://tools/speed_test_steps.gd") as GDScript).new()
	_steps.call_deferred("run", self)
