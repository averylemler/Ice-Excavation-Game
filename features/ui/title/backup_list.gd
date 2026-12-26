class_name BackupList
extends VBoxContainer
## The title screen's "Go back to an older save" page: one button per backup,
## newest first, with when it was saved, the pit and the money in it.
## READ-ONLY: asks SaveService to bring a backup back.

## Emitted after a backup became the save (the title screen then continues it).
signal restored()

const PIT_CONFIG: PitConfig = preload("res://data/pit/pit_config.tres")

var _list: VBoxContainer = VBoxContainer.new()
var _message: Label = Label.new()


func _ready() -> void:
	add_theme_constant_override("separation", 10)
	var note: Label = Label.new()
	note.text = "Pick one to play it. The save you have now is kept in this list."
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(note)
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size = Vector2(560, 400)
	add_child(scroll)
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 8)
	scroll.add_child(_list)
	_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(_message)


## Reads the backups from disk and lists them (call when the page opens).
func refresh() -> void:
	for old: Node in _list.get_children():
		_list.remove_child(old)
		old.queue_free()
	_message.text = ""
	for backup: Dictionary in SaveService.backups():
		var button: Button = Button.new()
		button.text = line_for(backup)
		button.custom_minimum_size = Vector2(0, 64)
		button.pressed.connect(_restore.bind(backup["path"] as String))
		_list.add_child(button)
	if _list.get_child_count() == 0:
		_message.text = "There are no older saves yet."


## Button text for a backup from SaveService.backups().
static func line_for(backup: Dictionary) -> String:
	var size: int = backup["size"]
	var pit: String = PIT_CONFIG.sizes[size].display_name + " pit" if size >= 0 and size < PIT_CONFIG.sizes.size() else "Pit"
	var before: String = "  (before a new pit)" if backup["kind"] == SaveFiles.OLD_PIT else ""
	return "%s%s\n%s, expedition %d, %s" % [when(backup["saved_at"] as String), before, pit,
			backup["expedition"], Format.money(backup["money"] as int)]


## "2026-12-26T21:05:10" -> "Dec 26, 9:05 PM".
static func when(saved_at: String) -> String:
	if saved_at.length() < 16:
		return "Unknown date"
	var t: Dictionary = Time.get_datetime_dict_from_datetime_string(saved_at, false)
	const MONTHS: PackedStringArray = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
	var hour: int = t["hour"]
	var month: int = t["month"]
	return "%s %d, %d:%02d %s" % [MONTHS[clampi(month, 1, 12) - 1], t["day"], (hour + 11) % 12 + 1, t["minute"],
			"PM" if hour >= 12 else "AM"]


func _restore(path: String) -> void:
	if SaveService.restore_backup(path):
		restored.emit()
	else:
		_message.text = "That save could not be read. Your current save was not changed."
