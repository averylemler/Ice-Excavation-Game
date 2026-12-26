extends RefCounted
## Steps of tools/speed_test.gd (see there).


## Runs the speed test, writes the result and quits `tree`.
func run(tree: SceneTree) -> void:
	var runner: SpeedRunner = SpeedRunner.new()
	var out: String = ""
	var version: String = ""
	for arg: String in OS.get_cmdline_user_args():
		var value: String = arg.get_slice("=", 1)
		match arg.get_slice("=", 0):
			"out": out = value
			"version": version = value
			"pictures": runner.pictures_dir = value
			"only": runner.only = value.split(",")
	runner.place_started.connect(func(title: String, _number: int, _count: int) -> void:
		print("%.0f s: %s" % [Time.get_ticks_msec() / 1000.0, title]))
	tree.root.add_child(runner)
	var result: Dictionary = await runner.run()
	result["version"] = version
	var text: String = JSON.stringify(result, "  ")
	print(text)
	if out != "":
		var file: FileAccess = FileAccess.open(out, FileAccess.WRITE)
		if file == null:
			push_error("Cannot write %s" % out)
			tree.quit(1)
			return
		file.store_string(text)
		file.close()
	tree.quit()
