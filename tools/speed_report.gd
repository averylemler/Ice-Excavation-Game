extends SceneTree
## Dev tool: adds speed test results to docs/speed/history.json, says what got
## slower or faster than the run before, and rebuilds docs/speed/index.html.
##   godot --headless --path . -s res://tools/speed_report.gd -- [version=abc1234] [label="What changed"] [date=2026-12-25] [a.json b.json ...]
## Several files = repeats of one version on one computer. No files = only
## rebuild the page. A result copied from the game works too.
## (The steps are in speed_report_steps.gd because autoloads are not visible to
## the script passed with -s.)

var _steps: RefCounted = null  # kept here so it is not freed before it runs


func _initialize() -> void:
	_steps = (load("res://tools/speed_report_steps.gd") as GDScript).new()
	_steps.call_deferred("run", self)
