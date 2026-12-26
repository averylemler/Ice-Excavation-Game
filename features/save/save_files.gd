class_name SaveFiles
extends RefCounted
## The save files on disk: writes a save safely, keeps backups, finds the
## newest one that can be read, and brings an older one back.
##   pit_1.save                 the save
##   pit_1_backup_1..N.save     the same pit, some minutes apart, 1 = newest
##   pit_1_old_pit_1..N.save    the last save of pits a new pit replaced
##   pit_1.save.bad             a save that could not be read (kept to look at)
## Must NOT know what is inside a save beyond its header and pit.

## What to do with the save that a new one replaces: a backup if the newest
## backup is old enough (WHEN_DUE), always a backup, or an old pit.
enum Keep {WHEN_DUE, AS_BACKUP, AS_OLD_PIT}

const CONFIG: SaveConfig = preload("res://data/save/save_config.tres")
const BACKUP: String = "backup"
const OLD_PIT: String = "old_pit"

var dir: String = ""
var _slot_name: String = ""


## Files of the slot `slot_name` ("pit_1") in the folder `folder`.
func _init(folder: String, slot_name: String) -> void:
	dir = folder
	_slot_name = slot_name


## Path of the save itself.
func main_path() -> String:
	return dir.path_join(_slot_name + ".save")


## Path of a backup: kind BACKUP or OLD_PIT, number 1 = newest.
func backup_path(kind: String, number: int) -> String:
	return dir.path_join("%s_%s_%d.save" % [_slot_name, kind, number])


## The save and its backups that exist, in the order loading tries them. Old
## pits are not in here: only the player can ask for those.
func load_order() -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	if FileAccess.file_exists(main_path()):
		out.append(main_path())
	out.append_array(_existing(BACKUP, CONFIG.backups_kept))
	return out


## Writes `data` as the save. The old save stays whole until the new one is
## completely on disk, so a crash or a full disk never costs both. `keep` says
## what happens to the save it replaces.
func write(data: Dictionary, keep: Keep) -> bool:
	DirAccess.make_dir_recursive_absolute(dir)
	var temp: String = main_path() + ".tmp"
	if not _write_file(temp, data):
		DirAccess.remove_absolute(temp)
		return false
	if FileAccess.file_exists(main_path()):
		if keep == Keep.AS_OLD_PIT:
			archive_as_old_pit()
		elif keep == Keep.AS_BACKUP or _backup_is_due():
			_shift_in(main_path(), BACKUP, CONFIG.backups_kept)
	var error: Error = DirAccess.rename_absolute(temp, main_path())
	if error != OK:
		Log.error(&"save", "Cannot replace %s: %s" % [main_path(), error_string(error)])
	return error == OK


## Reads a save file and upgrades it to the current format. {} if it can't be read.
func read(path: String) -> Dictionary:
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null or file.get_length() == 0:
		return {}
	var raw: Variant = file.get_var()
	file.close()
	if not raw is Dictionary:
		return {}
	var data: Dictionary = SaveMigrations.migrate(raw as Dictionary)
	return data if data.get("sections") is Dictionary else {}


## Moves a save that could not be used out of the way. Returns its new path.
func quarantine(path: String) -> String:
	var bad: String = path + ".bad"
	DirAccess.rename_absolute(path, bad)
	return bad


## Puts the save away as an old pit and drops the backups of that pit, so
## nothing is left to continue.
func archive_as_old_pit() -> void:
	if FileAccess.file_exists(main_path()):
		_shift_in(main_path(), OLD_PIT, CONFIG.old_pits_kept)
	for path: String in _existing(BACKUP, CONFIG.backups_kept):
		DirAccess.remove_absolute(path)


## What the player can go back to, newest first: one Dictionary per readable
## backup with path, kind, saved_at, size, money and expedition.
func backups() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for kind: String in [BACKUP, OLD_PIT]:
		var kept: int = CONFIG.backups_kept if kind == BACKUP else CONFIG.old_pits_kept
		for path: String in _existing(kind, kept):
			var data: Dictionary = read(path)
			if data.is_empty():
				continue
			var sections: Dictionary = data["sections"]
			out.append({"path": path, "kind": kind, "saved_at": str(data.get("saved_at", "")),
				"size": _value(sections, "pit", "size", -1), "money": _value(sections, "economy", "money", 0),
				"expedition": _value(sections, "expedition", "number", 1)})
	return out


## True if there is any backup to go back to (does not open the files).
func has_backups() -> bool:
	return not _existing(BACKUP, CONFIG.backups_kept).is_empty() \
			or not _existing(OLD_PIT, CONFIG.old_pits_kept).is_empty()


## Makes the backup at `path` the save. The save it replaces is always kept as
## a backup of the same kind, so this can be undone the same way.
func restore(path: String) -> bool:
	var data: Dictionary = read(path)
	if data.is_empty():
		return false
	var is_old_pit: bool = path.get_file().begins_with("%s_%s_" % [_slot_name, OLD_PIT])
	return write(data, Keep.AS_OLD_PIT if is_old_pit else Keep.AS_BACKUP)


func _write_file(path: String, data: Dictionary) -> bool:
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		Log.error(&"save", "Cannot write %s: %s" % [path, error_string(FileAccess.get_open_error())])
		return false
	var stored: bool = file.store_var(data)
	file.flush()
	var error: Error = file.get_error()
	file.close()
	if not stored or error != OK:
		Log.error(&"save", "Writing %s failed (%s): is the disk full?" % [path, error_string(error)])
		return false
	return true


# Each backup is a save that was moved aside, so its file time is when it was
# played. A time in the future (the PC's clock was changed) counts as due.
func _backup_is_due() -> bool:
	var newest: String = backup_path(BACKUP, 1)
	if not FileAccess.file_exists(newest):
		return true
	var age: float = Time.get_unix_time_from_system() - float(FileAccess.get_modified_time(newest))
	return age < 0.0 or age >= CONFIG.backup_minutes * 60.0


# Moves `path` in as number 1 of its kind; the others move up, the oldest goes.
func _shift_in(path: String, kind: String, kept: int) -> void:
	DirAccess.remove_absolute(backup_path(kind, kept))
	for number: int in range(kept - 1, 0, -1):
		if FileAccess.file_exists(backup_path(kind, number)):
			DirAccess.rename_absolute(backup_path(kind, number), backup_path(kind, number + 1))
	var error: Error = DirAccess.rename_absolute(path, backup_path(kind, 1))
	if error != OK:
		Log.error(&"save", "Cannot back up %s: %s" % [path, error_string(error)])


func _existing(kind: String, kept: int) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	for number: int in range(1, kept + 1):
		if FileAccess.file_exists(backup_path(kind, number)):
			out.append(backup_path(kind, number))
	return out


func _value(sections: Dictionary, section: String, key: String, fallback: int) -> int:
	var part: Variant = sections.get(section)
	var value: Variant = (part as Dictionary).get(key, fallback) if part is Dictionary else fallback
	return int(value as float) if value is float else (value as int if value is int else fallback)
