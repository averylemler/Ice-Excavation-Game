class_name TestCase
extends RefCounted
## Base class for automated tests. Put files named test_*.gd under tests/,
## extend TestCase, and write methods named test_*(). Use the check_* helpers.
## Run everything with:  godot --headless --path . -s res://tests/run_tests.gd

## Set by the runner so integration tests can add scenes and wait frames.
var tree: SceneTree = null
var failures: PackedStringArray = PackedStringArray()


## Optional: runs before each test method.
func before_each() -> void:
	pass


## Optional: runs after each test method.
func after_each() -> void:
	pass


func check(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)


func check_eq(actual: Variant, expected: Variant, message: String) -> void:
	if actual != expected:
		failures.append("%s (expected %s, got %s)" % [message, expected, actual])


func check_near(actual: float, expected: float, tolerance: float, message: String) -> void:
	if absf(actual - expected) > tolerance:
		failures.append("%s (expected %.4f +/- %.4f, got %.4f)" % [message, expected, tolerance, actual])


## Waits a number of rendered/processed frames (integration tests).
func wait_frames(count: int) -> void:
	for i: int in count:
		await tree.process_frame


## Waits (up to 20 s) until the pit level's loading screen has closed, since
## player input is paused while it is up.
func wait_for_loading_screen(level: Node) -> void:
	var loading: LoadingScreen = level.get_node("%LoadingScreen") as LoadingScreen
	var deadline: int = Time.get_ticks_msec() + 20000
	while loading.is_open() and Time.get_ticks_msec() < deadline:
		await tree.process_frame
