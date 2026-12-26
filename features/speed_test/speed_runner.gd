class_name SpeedRunner
extends Node
## Plays every place of the speed test one after another and hands back one
## result (SpeedResult's format). Uses its own save folder and puts everything
## it changed back. Started by SpeedTestScreen (in the game) and by
## tools/speed_test.gd (command line).

## A place is about to be measured ("Digging", 2 of 6).
signal place_started(title: String, number: int, count: int)

const TARGET_PATH: String = "res://data/speed_test/speed_target.tres"
const SAVE_DIR: String = "user://speed_test_saves"
const HEADLESS_FPS: int = 60
const PICTURE_SCALE: float = 0.6
const COUNTING_SCALE: float = 0.25
const TINY_WINDOW: Vector2i = Vector2i(160, 90)
const YARDSTICK_LOOPS: int = 300000
const YARDSTICK_TRIES: int = 8
## id, name on the chart page, script. A place that can't load in some version
## of the game is left out of that run. All are played in one pit, in this
## order: add new places at the end, so older numbers stay comparable.
const PLACES: Array[Array] = [
	["camp", "Standing at camp", "res://features/speed_test/scenarios/camp_scenario.gd"],
	["digging", "Digging with the jackhammer", "res://features/speed_test/scenarios/digging_scenario.gd"],
	["deep_pit", "Walking deep in the pit", "res://features/speed_test/scenarios/deep_pit_scenario.gd"],
	["find", "Moving beside a find", "res://features/speed_test/scenarios/find_scenario.gd"],
	["village", "Bearville at night", "res://features/speed_test/scenarios/village_scenario.gd"],
	["factory", "Busy ice factory", "res://features/speed_test/scenarios/factory_scenario.gd"],
]

var target: SpeedTarget = load(TARGET_PATH) as SpeedTarget
## Runs only these place ids (empty = all).
var only: PackedStringArray = PackedStringArray()
## Saves a picture of each place here after measuring it ("" = none).
var pictures_dir: String = ""


## Plays the places and returns the result.
func run() -> Dictionary:
	var old_save_dir: String = SaveService.save_dir
	var old_fps: int = Engine.max_fps
	var old_vsync: DisplayServer.VSyncMode = DisplayServer.window_get_vsync_mode()
	SaveService.save_dir = SAVE_DIR
	Engine.max_fps = 0
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var result: Dictionary = SpeedResult.create(get_viewport())
	result["yardstick_ms"] = _yardstick()
	var counting: bool = SpeedResult.is_software_renderer() and DisplayServer.get_name() != "headless"
	# Drawing is very slow there: SpeedProbe turns 3D on for a few frames, and
	# the loading screen gets a tiny window. (Not render_loop_enabled: the
	# engine still draws about every third frame with that off.)
	get_viewport().disable_3d = counting
	var window_size: Vector2i = get_window().size
	if counting:
		get_window().size = TINY_WINDOW
	var rig: SpeedRig = SpeedRig.new()
	place_started.emit("Making the pit", 0, PLACES.size())
	await rig.open(self, target)
	if counting:
		get_window().size = window_size
		# Same triangles and draw calls, far fewer pixels.
		get_viewport().msaa_3d = Viewport.MSAA_DISABLED
		get_viewport().scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
		get_viewport().scaling_3d_scale = COUNTING_SCALE
	result["new_pit_ms"] = rig.new_pit_ms
	result["all_ice_ms"] = rig.all_ice_ms
	var number: int = 0
	for place: Array in PLACES:
		number += 1
		var id: String = place[0]
		if not only.is_empty() and not only.has(id):
			continue
		var script: GDScript = load(place[2] as String) as GDScript
		if script == null or not script.can_instantiate():
			continue
		place_started.emit(place[1], number, PLACES.size())
		(result["places"] as Dictionary)[id] = await _measure(script.new() as SpeedScenario, rig)
		if pictures_dir != "":
			await _take_picture(id, rig)
			get_viewport().disable_3d = counting
	await rig.close()
	get_viewport().disable_3d = false
	result["yardstick_ms"] = maxf(result["yardstick_ms"] as float, _yardstick())
	SaveService.save_dir = old_save_dir
	Engine.max_fps = old_fps
	DisplayServer.window_set_vsync_mode(old_vsync)
	return result


func _measure(scenario: SpeedScenario, rig: SpeedRig) -> Dictionary:
	var headless: bool = DisplayServer.get_name() == "headless"
	scenario.rig = rig
	rig.start_place()
	await scenario.set_up()
	await rig.frames(10)
	# With a window: as fast as the computer can. Without one: 60 frames a
	# second, or thousands of empty frames would hide the work.
	Engine.max_fps = HEADLESS_FPS if headless else 0
	var probe: SpeedProbe = SpeedProbe.new()
	probe.drawing = not headless
	probe.time_drawing = not headless and not SpeedResult.is_software_renderer()
	add_child(probe)
	probe.start(scenario, target.warm_up_seconds, target.measure_seconds)
	await probe.finished
	Engine.max_fps = 0
	var numbers: Dictionary = probe.numbers()
	scenario.tear_down()
	probe.queue_free()
	return numbers


func _take_picture(id: String, rig: SpeedRig) -> void:
	var scale: float = get_viewport().scaling_3d_scale
	get_viewport().scaling_3d_scale = maxf(scale, PICTURE_SCALE)
	get_viewport().disable_3d = false
	await rig.frames(2)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg(pictures_dir.path_join(id + ".jpg"), 0.85)
	get_viewport().scaling_3d_scale = scale


# How long a fixed piece of work takes (ms), the best of a few tries. The game
# never changes it, so when it is slower than usual the computer was busy and
# the run is marked on the chart page.
func _yardstick() -> float:
	var best: float = INF
	for attempt: int in YARDSTICK_TRIES:
		var t0: int = Time.get_ticks_usec()
		var sum: float = 0.0
		for i: int in YARDSTICK_LOOPS:
			sum += sqrt(float(i)) * 0.5
		best = minf(best, (Time.get_ticks_usec() - t0) / 1000.0)
	return best
