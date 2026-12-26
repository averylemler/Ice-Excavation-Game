extends RefCounted
## Steps of tools/speed_report.gd (see there).

const HISTORY: String = "res://docs/speed/history.json"
const TEMPLATE: String = "res://docs/speed/template.html"
const PAGE: String = "res://docs/speed/index.html"
const PICTURES: String = "res://docs/speed/pictures"
const DATA_MARK: String = "/*SPEED_DATA*/null"


## Adds the files, writes the history and the page, prints the changes.
func run(tree: SceneTree) -> void:
	var results: Array[Dictionary] = []
	var given: Dictionary[String, String] = {}
	for arg: String in OS.get_cmdline_user_args():
		var name: String = arg.get_slice("=", 0)
		if name in ["version", "label", "date"]:
			given[name] = arg.substr(name.length() + 1)
			continue
		var result: Dictionary = _read(arg)
		if not result.has("places"):
			push_error("%s is not a speed test result" % arg)
			tree.quit(1)
			return
		results.append(result)
	var runs: Array = _read(HISTORY).get("runs", [])
	var added: Dictionary = {}
	if not results.is_empty():
		added = SpeedHistory.join(results)
		for name: String in given:
			added[name] = given[name]
		SpeedHistory.add(runs, added)
	SpeedHistory.mark(runs)
	_write(HISTORY, JSON.stringify({"runs": runs}, " ") + "\n")
	_write_page(runs)
	for i: int in runs.size():
		var run: Dictionary = runs[i]
		if run == added:
			_print_changes(run)
	tree.quit()


func _print_changes(run: Dictionary) -> void:
	if run["busy"] as bool:
		print("WARNING: the computer was busy during this run; run it again.")
	var changes: Array = run["changes"]
	if changes.is_empty():
		print("Nothing got clearly slower or faster than the run before on this computer.")
	for change: Dictionary in changes:
		var slower: bool = change["slower"]
		print("%s %s %s: %.1f -> %.1f" % ["SLOWER" if slower else "faster", change["place"],
				change["metric"], change["before"], change["now"]])


func _write_page(runs: Array) -> void:
	var places: Array[Dictionary] = []
	for place: Array in SpeedRunner.PLACES:
		var picture: String = PICTURES.path_join("%s.jpg" % place[0])
		var bytes: PackedByteArray = FileAccess.get_file_as_bytes(picture) if FileAccess.file_exists(picture) else PackedByteArray()
		places.append({"id": place[0], "title": place[1], "picture": Marshalls.raw_to_base64(bytes)})
	var target: SpeedTarget = load(SpeedRunner.TARGET_PATH) as SpeedTarget
	var data: String = JSON.stringify({"target": target.to_dict(), "places": places, "runs": runs})
	_write(PAGE, FileAccess.get_file_as_string(TEMPLATE).replace(DATA_MARK, data.replace("</", "<\\/")))


func _read(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return parsed if parsed is Dictionary else {}


func _write(path: String, text: String) -> void:
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		push_error("Cannot write %s" % path)
		return
	file.store_string(text)
	file.close()
