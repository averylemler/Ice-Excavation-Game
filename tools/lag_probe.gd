extends SceneTree
## Dev tool: reproduces "lag deep in the pit" (BUGS B-033). Makes Avery's pit,
## digs a room about 4 m down, stands the player in it and saws into the wall
## with the Hand Saw at its real pace, then prints how long each frame took
## on the main thread and where the time went (worst frames first), also
## with the F3 overlay open, and how many triangles each kind of ice has.
##   godot --headless --path . -s res://tools/lag_probe.gd [-- seconds]
## With a renderer (no --headless) it instead prints draw calls, triangles and
## render times from inside the room with sealed pockets drawn and hidden
## (PitAirMap); add "overdraw" after the seconds for the overdraw view.
## (The steps live in lag_probe_steps.gd because autoloads such as
## GameSession are not visible to the script passed with -s.)

var _steps: RefCounted = null  # kept here so it is not freed before it runs


func _initialize() -> void:
	_steps = (load("res://tools/lag_probe_steps.gd") as GDScript).new()
	_steps.call_deferred("run", self)
