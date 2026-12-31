extends Node
## Autoload "CrashReports": notices that the game stopped without closing
## properly last time and writes a report about it for the player to send.
## How: a small marker file exists while the game runs and is removed when it
## closes. If it is still there at the next start, the last session crashed (or
## was killed), and its log goes into user://crash_reports/ with the PC's details.
## Only exported games do this: in the Godot editor, the Stop button looks
## just like a crash. Nothing is ever sent anywhere.
## Must NOT hold game state.

const CONFIG: CrashConfig = preload("res://data/crash_reports/crash_config.tres")
const LOG_DIR: String = "user://logs"

## Folder for the marker and the reports. Tests point this elsewhere.
var report_dir: String = "user://crash_reports"
## The report written at this start ("" = the last session closed normally).
var new_report: String = ""
var _watching: bool = false


func _ready() -> void:
	if not OS.has_feature("editor"):
		start_watching()


func _exit_tree() -> void:
	stop_watching()


## Writes a report if the last session never closed, then marks this one as running.
func start_watching() -> void:
	DirAccess.make_dir_recursive_absolute(report_dir)
	if FileAccess.file_exists(_marker_path()):
		new_report = _write_report(FileAccess.get_file_as_string(_marker_path()), _last_log())
		Log.warn(&"app", "The last session did not close properly; report: %s" % new_report)
	var file: FileAccess = FileAccess.open(_marker_path(), FileAccess.WRITE)
	if file == null:
		Log.warn(&"app", "Cannot write %s: crashes will not be noticed" % _marker_path())
		return
	file.store_string(system_text())
	file.close()
	_watching = true


## Marks this session as closed properly.
func stop_watching() -> void:
	if _watching:
		DirAccess.remove_absolute(_marker_path())
		_watching = false


## Opens the folder with the saves, logs and crash reports in the file manager.
func open_folder() -> void:
	OS.shell_open(ProjectSettings.globalize_path("user://"))


## About this session and PC: game version, Windows version, graphics card.
func system_text() -> String:
	var memory: Dictionary = OS.get_memory_info()
	var physical: int = memory.get("physical", 0)
	return "\n".join(PackedStringArray([
		"Started: %s" % Time.get_datetime_string_from_system(false, true),
		"Game version: %s" % ProjectSettings.get_setting("application/config/version", "dev"),
		"Engine: Godot %s" % Engine.get_version_info()["string"],
		"System: %s %s" % [OS.get_distribution_name(), OS.get_version()],
		"Processor: %s (%d threads)" % [OS.get_processor_name(), OS.get_processor_count()],
		"Memory: %.1f GB" % (physical / 1073741824.0),
		"Graphics card: %s (%s)" % [RenderingServer.get_video_adapter_name(),
			RenderingServer.get_video_adapter_api_version()],
	]))


## The text of a report: what `session` (system_text of the crashed session)
## says, the errors in its log, then the end of the log.
func report_text(session: String, log_text: String) -> String:
	var lines: PackedStringArray = private(log_text).split("\n")
	var errors: PackedStringArray = PackedStringArray()
	for line: String in lines:
		if line.contains("ERROR") or line.contains("CrashHandlerException") or line.contains("Program crashed"):
			errors.append(line)
	return "\n".join(PackedStringArray([
		"The game stopped without closing properly.", "", session, "",
		"== Errors (last %d of %d) ==" % [mini(errors.size(), CONFIG.error_lines), errors.size()],
		"\n".join(errors.slice(-CONFIG.error_lines)), "",
		"== End of the log ==", "\n".join(lines.slice(-CONFIG.log_lines)), ""]))


## Takes the player's Windows user name out of file paths, so a report can be
## shared.
func private(text: String) -> String:
	var home: String = OS.get_environment("USERPROFILE" if OS.has_feature("windows") else "HOME")
	if home.length() < 4:
		return text
	return text.replace(home, "~").replace(home.replace("\\", "/"), "~")


## Lines for the debug overlay's Crash logs panel.
func debug_lines() -> PackedStringArray:
	return PackedStringArray([
		"watching %s, reports %d" % [_watching, _reports().size()],
		"last session: %s" % ("closed normally" if new_report == "" else "crashed, " + new_report.get_file()),
	])


func _write_report(session: String, log_text: String) -> String:
	var stamp: String = Time.get_datetime_string_from_system().replace(":", "-")
	var path: String = report_dir.path_join("crash_%s.txt" % stamp)
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return ""
	file.store_string(report_text(session, log_text))
	file.close()
	var reports: PackedStringArray = _reports()
	for i: int in reports.size() - CONFIG.reports_kept:
		DirAccess.remove_absolute(report_dir.path_join(reports[i]))
	return path


# Report file names, oldest first (the date is in the name).
func _reports() -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	for file: String in DirAccess.get_files_at(report_dir):
		if file.begins_with("crash_"):
			out.append(file)
	out.sort()
	return out


# The log of the session before this one. Godot writes godot.log and renames
# the last one with its date at every start (project setting file_logging).
func _last_log() -> String:
	var newest: String = ""
	var newest_time: int = 0
	for file: String in DirAccess.get_files_at(LOG_DIR):
		var time: int = FileAccess.get_modified_time(LOG_DIR.path_join(file))
		if file != "godot.log" and time >= newest_time:
			newest = file
			newest_time = time
	return FileAccess.get_file_as_string(LOG_DIR.path_join(newest)) if newest != "" else ""


func _marker_path() -> String:
	return report_dir.path_join("running.txt")
