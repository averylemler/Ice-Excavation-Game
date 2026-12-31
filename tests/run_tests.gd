extends SceneTree
## Test runner. Finds every tests/**/test_*.gd, runs each test_* method and
## prints PASS/FAIL. Exit code 0 = all passed, 1 = something failed.
##   godot --headless --path . -s res://tests/run_tests.gd
## Optional filter:  ... -s res://tests/run_tests.gd -- economy
## Everything, several files at the same time (much faster): tools/run_tests.sh

const TEST_ROOT: String = "res://tests"


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var filter: String = ""
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.size() > 0:
		filter = args[0]
	var files: PackedStringArray = _find_tests(TEST_ROOT)
	var passed: int = 0
	var failed: int = 0
	for path: String in files:
		if filter != "" and not path.contains(filter):
			continue
		var script: GDScript = load(path) as GDScript
		if script == null or not script.can_instantiate():
			failed += 1
			print("  FAIL  %s :: does not load (see the errors above)" % path.get_file())
			continue
		for method: Dictionary in script.get_script_method_list():
			var name: String = method["name"]
			if not name.begins_with("test_"):
				continue
			var test: TestCase = script.new() as TestCase
			test.tree = self
			var t0: int = Time.get_ticks_msec()
			await test.before_each()
			await test.call(name)
			await test.after_each()
			var seconds: float = (Time.get_ticks_msec() - t0) / 1000.0
			if test.failures.is_empty():
				passed += 1
				print("  PASS  %s :: %s (%.1f s)" % [path.get_file(), name, seconds])
			else:
				failed += 1
				print("  FAIL  %s :: %s (%.1f s)" % [path.get_file(), name, seconds])
				for f: String in test.failures:
					print("        - " + f)
	print("\n%d passed, %d failed" % [passed, failed])
	quit(1 if failed > 0 else 0)


func _find_tests(dir: String) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	for entry: String in ResourceLoader.list_directory(dir):
		if entry.ends_with("/"):
			out.append_array(_find_tests(dir.path_join(entry.trim_suffix("/"))))
		elif entry.begins_with("test_") and entry.ends_with(".gd"):
			out.append(dir.path_join(entry))
	out.sort()
	return out
