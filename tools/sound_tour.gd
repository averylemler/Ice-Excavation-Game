extends SceneTree
## Dev tool: plays one part of the game by itself so it can be filmed with
## its sound: "walk", "dig", "deep", "machines", "bears" or "night". Prints
## "FILM <seconds>" when the part starts and "CUT <seconds>" when it ends.
## Needs a display/GPU.
##   godot --path . --rendering-driver opengl3 --write-movie /tmp/dig.avi --fixed-fps 30 -s res://tools/sound_tour.gd -- dig 30 [fast]
## (30 = the same frame rate again; "fast" draws plainer, for a PC without a graphics card.)
## (The steps live in sound_tour_steps.gd because autoloads are not visible to
## the script passed with -s.)

var _steps: RefCounted = null  # kept here so it is not freed before it runs


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	_steps = (load("res://tools/sound_tour_steps.gd") as GDScript).new()
	_steps.call_deferred("run", self, args[0] if args.size() > 0 else "walk",
			args[1].to_float() if args.size() > 1 else 30.0, args.has("fast"))
