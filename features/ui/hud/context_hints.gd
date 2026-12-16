class_name ContextHints
extends VBoxContainer
## Bottom-left hints that change with what you are doing (Avery's UI pass,
## replacing the long row of every key): a few keycap rows such as
## [Left click] Chip ice, [B] Build, [N] Finish the belt. The list of hints
## comes from a source Callable set by the level (it knows the services);
## every key is listed in Settings > Controls and on F1. READ-ONLY.

const REFRESH_SECONDS: float = 0.3
## Most hints shown at once.
const MAX_HINTS: int = 6

var _source: Callable
var _wait: float = 0.0
var _shown: String = ""


func _ready() -> void:
	add_theme_constant_override("separation", 6)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## Sets where hints come from: a Callable returning Array[Dictionary] of
## {"key": String, "text": String}, most important first.
func set_source(source: Callable) -> void:
	_source = source
	_wait = 0.0


## The hints shown now, one "key|text" per line (tests, debug panel).
func shown() -> String:
	return _shown


func _process(delta: float) -> void:
	_wait -= delta
	if _wait > 0.0 or not _source.is_valid():
		return
	_wait = REFRESH_SECONDS
	var hints: Array = _source.call()
	var lines: PackedStringArray = []
	for hint: Dictionary in hints.slice(0, MAX_HINTS):
		lines.append("%s|%s" % [hint["key"], hint["text"]])
	var joined: String = "\n".join(lines)
	if joined == _shown:
		return
	_shown = joined
	for child: Node in get_children():
		child.queue_free()
	var style: UiStyleConfig = UiStyle.config()
	for hint: Dictionary in hints.slice(0, MAX_HINTS):
		var key: String = hint["key"]
		var text: String = hint["text"]
		var row: HBoxContainer = UiStyle.key_row(key, text, style.small_size + 1, style.white if key != "" else style.cream)
		for child: Node in row.get_children():
			if child is Label:
				(child as Label).add_theme_constant_override("outline_size", 2)
		add_child(row)
