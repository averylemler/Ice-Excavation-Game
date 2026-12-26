extends TestCase
## Crash notices and reports (features/crash_reports/crash_reports.gd).

const DIR: String = "user://test_crash_reports"

var reports: Node = null


func before_each() -> void:
	_wipe()
	reports = _start()


func after_each() -> void:
	reports.free()
	_wipe()


func test_normal_close_gives_no_report() -> void:
	reports.call("start_watching")
	check(FileAccess.file_exists(DIR.path_join("running.txt")), "marked as running")
	reports.call("stop_watching")
	reports.free()
	reports = _start()
	reports.call("start_watching")
	check_eq(reports.get("new_report"), "", "no report after a normal close")


func test_crash_gives_a_report_with_the_pc_and_errors() -> void:
	reports.call("start_watching")
	reports.set("_watching", false)  # the game died here: nothing was tidied up
	reports.free()
	reports = _start()
	reports.call("start_watching")
	var path: String = reports.get("new_report")
	check(FileAccess.file_exists(path), "a report was written")
	var text: String = FileAccess.get_file_as_string(path)
	check(text.contains("Graphics card:") and text.contains("Game version:"), "says which PC and version")
	var made: String = reports.call("report_text", "Game version: 9", "hello\nSCRIPT ERROR: oh no\nbye")
	check(made.contains("last 1 of 1") and made.contains("SCRIPT ERROR: oh no"), "errors are listed first")


func test_only_the_newest_reports_are_kept() -> void:
	DirAccess.make_dir_recursive_absolute(DIR)
	var kept: int = (load("res://data/crash_reports/crash_config.tres") as CrashConfig).reports_kept
	for i: int in kept + 3:
		_touch(DIR.path_join("crash_2020-01-%02dT00-00-00.txt" % (i + 1)))
	_touch(DIR.path_join("running.txt"))
	reports.call("start_watching")
	check_eq(DirAccess.get_files_at(DIR).size(), kept + 1, "old reports deleted (plus the marker)")
	check(FileAccess.file_exists(reports.get("new_report") as String), "the new report is kept")


func test_user_name_is_taken_out() -> void:
	var home: String = OS.get_environment("USERPROFILE" if OS.has_feature("windows") else "HOME")
	if home.length() >= 4:
		check_eq(reports.call("private", "at " + home + "/saves"), "at ~/saves", "no user name in a report")


func _start() -> Node:
	var node: Node = (load("res://features/crash_reports/crash_reports.gd") as GDScript).new() as Node
	node.set("report_dir", DIR)
	return node


func _touch(path: String) -> void:
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	file.store_string("x")
	file.close()


func _wipe() -> void:
	for file: String in DirAccess.get_files_at(DIR):
		DirAccess.remove_absolute(DIR.path_join(file))
