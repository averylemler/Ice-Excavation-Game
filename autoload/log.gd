extends Node
## Autoload "Log": categorised logging for the whole game.
## Usage: Log.info(&"ice", "rebuilt 3 chunks"). Categories can be switched off
## at runtime with the cheat `log <category> off` to cut noise while debugging.
## Must NOT hold game state or contain game logic.

## Emitted for every line that is printed, so the cheat console can mirror it.
signal line_logged(text: String)

const KNOWN_CATEGORIES: Array[StringName] = [
	&"app", &"net", &"ice", &"carve", &"specimen", &"tools", &"inventory",
	&"economy", &"upgrades", &"progression", &"player", &"save", &"debug",
]

## Very chatty categories start switched off (printing every hit slows the
## editor's Output panel). Turn on with the cheat `log carve on`.
var _disabled: Dictionary[StringName, bool] = {&"carve": true}


## Logs an informational line if the category is enabled.
func info(category: StringName, message: String) -> void:
	if _disabled.get(category, false):
		return
	_emit("[%s] %s" % [category, message])


## Logs a warning (always printed, also sent to Godot's warning list).
func warn(category: StringName, message: String) -> void:
	var text: String = "[%s] WARNING: %s" % [category, message]
	push_warning(text)
	_emit(text)


## Logs an error (always printed, also sent to Godot's error list).
func error(category: StringName, message: String) -> void:
	var text: String = "[%s] ERROR: %s" % [category, message]
	push_error(text)
	_emit(text)


## Turns a category on or off.
func set_category_enabled(category: StringName, enabled: bool) -> void:
	_disabled[category] = not enabled


## True if info() lines for this category are printed.
func is_category_enabled(category: StringName) -> bool:
	return not _disabled.get(category, false)


func _emit(text: String) -> void:
	var stamped: String = "%.2f %s" % [Time.get_ticks_msec() / 1000.0, text]
	print(stamped)
	line_logged.emit(stamped)
