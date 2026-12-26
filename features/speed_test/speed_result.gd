class_name SpeedResult
## The format of a speed test result: which version, which computer, and each
## place's numbers. Only runs with the same `computer` are ever compared: a
## faster computer must not look like a faster game. Must NOT hold a computer
## name, user name or path: results are pasted in chats and kept in the repo.

const FORMAT: int = 1
const FOLDER: String = "user://speed_tests"


## An empty result for this version and computer.
static func create(viewport: Viewport) -> Dictionary:
	var headless: bool = DisplayServer.get_name() == "headless"
	var out: Dictionary = {
		"format": FORMAT,
		"date": Time.get_datetime_string_from_system(true),
		"version": "",
		"computer": {
			"processor": OS.get_processor_name().strip_edges(),
			"threads": OS.get_processor_count(),
			"system": OS.get_name(),
			"graphics_card": "none" if headless else RenderingServer.get_video_adapter_name(),
		},
		"graphics_trusted": not headless and not is_software_renderer(),
		"places": {},
	}
	if not headless:
		out["window"] = "%d x %d" % [viewport.get_window().size.x, viewport.get_window().size.y]
		out["graphics"] = GameSettings.current().preset().display_name
	return out


## True if a processor pretends to be the graphics card (cloud computers): the
## counts are right then, the times mean nothing.
static func is_software_renderer() -> bool:
	return RenderingServer.get_video_adapter_type() == RenderingDevice.DEVICE_TYPE_CPU


## Writes the result to the player's folder; returns the full path ("" = failed).
static func save(result: Dictionary) -> String:
	DirAccess.make_dir_recursive_absolute(FOLDER)
	var date: String = result["date"]
	var path: String = FOLDER.path_join("speed_%s.json" % date.replace(":", "-"))
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		Log.error(&"debug", "Cannot write %s" % path)
		return ""
	file.store_string(JSON.stringify(result, "  "))
	file.close()
	return ProjectSettings.globalize_path(path)
