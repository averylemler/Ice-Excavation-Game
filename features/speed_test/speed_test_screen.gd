class_name SpeedTestScreen
extends Node
## The speed test inside the game (cheat `speed_test`): plays every place by
## itself, then shows each one as OK, slow or too slow with a button that
## copies the numbers. The player's own pit was saved before and is not
## touched. READ-ONLY apart from running SpeedRunner.

const SCENE: String = "res://features/speed_test/speed_test.tscn"
const MARGIN: int = 24
const LAYER: int = 100
const WORDS: Dictionary[SpeedTarget.Verdict, String] = {
	SpeedTarget.Verdict.NONE: "-", SpeedTarget.Verdict.PASS: "OK",
	SpeedTarget.Verdict.WARN: "A bit slow", SpeedTarget.Verdict.FAIL: "Too slow",
}

var _runner: SpeedRunner = SpeedRunner.new()
var _layer: CanvasLayer = CanvasLayer.new()
var _box: VBoxContainer = VBoxContainer.new()
var _status: Label = null


## Saves the pit and starts the test. Returns what to tell the player.
static func start(tree: SceneTree) -> String:
	if Net.is_online():
		return "leave the co-op game first"
	SaveService.save_now()
	tree.change_scene_to_file.call_deferred(SCENE)
	return "saved your pit; starting the speed test"


func _ready() -> void:
	_layer.layer = LAYER
	add_child(_layer)
	var card: PanelContainer = UiStyle.card()
	card.position = Vector2(MARGIN, MARGIN)
	_layer.add_child(card)
	card.add_child(_box)
	_status = UiStyle.new_label("", UiStyle.config().text_size, UiStyle.config().cream)
	_box.add_child(_status)
	add_child(_runner)
	_runner.place_started.connect(_on_place_started)
	_show_result(await _runner.run())


func _on_place_started(title: String, number: int, count: int) -> void:
	var place: String = "%d of %d: %s" % [number, count, title] if number > 0 else "(%s)" % title.to_lower()
	_status.text = "Speed test %s\nHands off the mouse and keyboard, please. It plays by itself for about two minutes." % place


func _show_result(result: Dictionary) -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var path: String = SpeedResult.save(result)
	_status.text = "Speed test done%s" % (". The limits are for a stand-in computer until yours is known."
			if _runner.target.is_placeholder else "")
	var grid: GridContainer = GridContainer.new()
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", MARGIN)
	_box.add_child(grid)
	for heading: String in ["Place", "Frames a second", "Graphics card", "Game work", ""]:
		_cell(grid, heading)
	var places: Dictionary = result["places"]
	for place: Array in SpeedRunner.PLACES:
		if not places.has(place[0]):
			continue
		var n: Dictionary = places[place[0]]
		var frame_ms: float = n.get("frame_ms", 0.0)
		var gpu_ms: float = n.get("gpu_ms", 0.0)
		var work_ms: float = n.get("work_ms", 0.0)
		_cell(grid, place[1] as String)
		_cell(grid, "%.0f" % (1000.0 / frame_ms) if frame_ms > 0.0 else "-")
		_cell(grid, "%.1f ms" % gpu_ms if gpu_ms > 0.0 else "-")
		_cell(grid, "%.1f ms" % work_ms)
		_cell(grid, WORDS[_runner.target.judge_place(n)])
	var copy: Button = Button.new()
	copy.text = "Copy the results"
	copy.pressed.connect(func() -> void:
		DisplayServer.clipboard_set(JSON.stringify(result))
		copy.text = "Copied: paste them to Claude")
	_box.add_child(copy)
	var back: Button = Button.new()
	back.text = "Back to the title screen"
	back.pressed.connect(func() -> void: get_tree().change_scene_to_file(PitLaunch.TITLE_SCENE))
	_box.add_child(back)
	if path != "":
		_box.add_child(UiStyle.new_label("Also saved in %s" % path, UiStyle.config().small_size, UiStyle.config().cream))
	copy.grab_focus()


func _cell(grid: GridContainer, text: String) -> void:
	grid.add_child(UiStyle.new_label(text, UiStyle.config().text_size, UiStyle.config().cream))
