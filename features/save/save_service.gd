extends Node
## Autoload "SaveService": saves and loads the current dig. Host only.
## A save file = header (schema_version, game version, date) + one section per
## service, each made by that service's get_snapshot(). Saves on quit, every
## few minutes (SaveConfig), and when a specimen is freed. The files and their
## backups are SaveFiles' job.
## Must NOT know what is inside each section (services own their data).

const SLOT: int = 1

## Folder for save files. Tests point this elsewhere so they never touch real saves.
var save_dir: String = "user://saves":
	set(value):
		save_dir = value
		_files = SaveFiles.new(value, "pit_%d" % SLOT)
		_seed_on_disk = 0
## When the backup was saved that had to be loaded because the save itself
## could not be read ("" = the save loaded normally). Set by load_into_session.
var loaded_backup_at: String = ""
var _files: SaveFiles = SaveFiles.new("user://saves", "pit_%d" % SLOT)
## Seed of the pit in the save file (0 = not looked at yet).
var _seed_on_disk: int = 0
var _autosave_timer: Timer = Timer.new()
var _skip_save_on_quit: bool = false
## True after the player died alone: nothing is saved until the level
## reloads, so the last save is the one they go back to (hold_saves).
var _held: bool = false


func _ready() -> void:
	_autosave_timer.wait_time = SaveFiles.CONFIG.autosave_seconds
	_autosave_timer.timeout.connect(func() -> void: save_now())
	add_child(_autosave_timer)
	GameSession.session_began.connect(_on_session_began)
	GameSession.session_ending.connect(func() -> void: _autosave_timer.stop())
	get_tree().auto_accept_quit = false


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		if not _skip_save_on_quit and not _held:
			save_now()
		get_tree().quit()


## Path of the save file ("pit_1.save"; the removed single-block levels used
## "slot_1.save", which is never read or touched).
func save_path() -> String:
	return _files.main_path()


## True if a saved pit exists, or a backup of it (works before the pit level
## is loaded, e.g. on the title screen).
func has_save() -> bool:
	return not _files.load_order().is_empty()


## The backups the player can go back to (see SaveFiles.backups).
func backups() -> Array[Dictionary]:
	return _files.backups()


## True if there is a backup to go back to.
func has_backups() -> bool:
	return _files.has_backups()


## Makes a backup (a path from backups()) the save to continue. Only for the
## title screen: a running pit would save over it. True on success.
func restore_backup(path: String) -> bool:
	if GameSession.is_active() or not _files.restore(path):
		return false
	_seed_on_disk = 0
	Log.info(&"save", "Went back to %s" % path)
	return true


## Stops (true) or allows again (false) every save, autosave and save on
## quit. The game-over screen holds saves so a death is never written over
## the last save; a new session lets them through again.
func hold_saves(on: bool) -> void:
	_held = on


## True while saves are held (hold_saves).
func saves_held() -> bool:
	return _held


## Writes the current dig to disk. Returns true on success.
func save_now() -> bool:
	if not Net.is_host() or not GameSession.is_active() or _held:
		return false
	_skip_save_on_quit = false
	var new_pit: bool = _saved_pit_seed() not in [0, GameSession.pit.seed]
	if not _files.write(build_save_data(), SaveFiles.Keep.AS_OLD_PIT if new_pit else SaveFiles.Keep.WHEN_DUE):
		return false
	_seed_on_disk = GameSession.pit.seed
	Log.info(&"save", "Saved to %s" % save_path())
	return true


## Loads the save into the live services. A save that can't be read is moved
## aside and the newest backup is tried instead. Returns true if one was applied.
func load_into_session() -> bool:
	loaded_backup_at = ""
	if not Net.is_host():
		return false
	for path: String in _files.load_order():
		var data: Dictionary = _files.read(path)
		if data.is_empty():
			_quarantine(path, "is unreadable or from a newer version")
			continue
		if not apply_sections(data["sections"] as Dictionary):
			_quarantine(path, "did not match this level")
			continue
		if path != save_path():
			loaded_backup_at = str(data.get("saved_at", "?"))
		_seed_on_disk = GameSession.pit.seed
		Log.info(&"save", "Loaded save (schema %d) from %s" % [data["schema_version"], path])
		return true
	return false


## Size (index into PitConfig.sizes) of the saved pit, or -1 if there is no
## readable save. Works before the pit level loads (title screen's Co-op menu).
func saved_pit_size() -> int:
	for path: String in _files.load_order():
		var pit: Dictionary = _pit_section(path)
		if not pit.is_empty():
			var size: int = pit.get("size", 1)
			return size
	return -1


## Drops the save and its backups, so there is nothing to continue (cheat
## `save_delete`). The save is kept as an old pit in case it was a mistake.
func delete_save() -> void:
	_skip_save_on_quit = true  # otherwise quitting would write it right back
	_files.archive_as_old_pit()
	_seed_on_disk = 0


## Lines for the debug overlay's Save panel.
func debug_lines() -> PackedStringArray:
	return PackedStringArray([
		"files %s  held %s" % [", ".join(Array(_files.load_order()).map(func(p: String) -> String: return p.get_file())), _held],
		"next autosave in %.0f s, loaded from a backup: %s" % [_autosave_timer.time_left,
			loaded_backup_at if loaded_backup_at != "" else "no"],
	])


## The full save dictionary for the current session (also used by save_dump).
func build_save_data() -> Dictionary:
	return {
		"schema_version": SaveMigrations.CURRENT_SCHEMA,
		"game_version": str(ProjectSettings.get_setting("application/config/version", "dev")),
		"saved_at": Time.get_datetime_string_from_system(),
		"sections": _build_sections(),
	}


func _build_sections() -> Dictionary:
	var sections: Dictionary = {
		"ice": GameSession.ice.get_snapshot(),
		"specimen": GameSession.specimen.get_snapshot(),
		"inventory": GameSession.inventory.get_snapshot(),
		"economy": GameSession.economy.get_snapshot(),
		"upgrades": GameSession.upgrades.get_snapshot(),
		"pit": GameSession.pit.get_snapshot(),
		"machines": GameSession.machines.get_snapshot(),
		"rumors": GameSession.rumors.get_snapshot(),
	}
	if GameSession.collection != null:
		sections["collection"] = GameSession.collection.get_snapshot()
	if GameSession.rappel != null:
		sections["rappel"] = GameSession.rappel.get_snapshot()
	if GameSession.village != null:
		sections["village"] = GameSession.village.get_snapshot()
	if GameSession.caves != null:
		sections["caves"] = GameSession.caves.get_snapshot()
	if GameSession.cave_ins != null:
		sections["cave_ins"] = GameSession.cave_ins.get_snapshot()
	if GameSession.expedition != null:
		sections["expedition"] = GameSession.expedition.get_snapshot()
	if GameSession.hearthstar != null:
		sections["hearthstar"] = GameSession.hearthstar.get_snapshot()
	if GameSession.robots != null:
		sections["robots"] = GameSession.robots.get_snapshot()
		sections["hopper"] = GameSession.hopper.get_snapshot()
		sections["conveyor"] = GameSession.conveyor.get_snapshot()
		sections["line_machines"] = GameSession.line_machines.get_snapshot()
		if GameSession.blueprints != null:
			sections["blueprints"] = GameSession.blueprints.get_snapshot()
	if GameSession.workers != null:
		sections["workers"] = GameSession.workers.get_snapshot()
		sections["milestones"] = GameSession.milestones.get_snapshot()
	if GameSession.day_night != null:
		sections["day_night"] = GameSession.day_night.get_snapshot()
	if GameSession.blocks != null:
		sections["ice_blocks"] = GameSession.blocks.get_snapshot()
	if GameSession.tool_rack != null:
		sections["tool_rack"] = GameSession.tool_rack.get_snapshot()
	if GameSession.building != null:
		sections["building"] = GameSession.building.get_snapshot()
	return sections


## Hands each section to its service. Returns false if the ice did not fit
## or the data has no pit (not an open pit save).
func apply_sections(sections: Dictionary) -> bool:
	if not sections.has("pit"):
		Log.error(&"save", "Data is not from an open pit")
		return false
	if GameSession.expedition != null:  # older saves have none: expedition 1
		GameSession.expedition.load_snapshot(_section(sections, "expedition"))
	if GameSession.hearthstar != null:  # older saves have none: no pieces
		GameSession.hearthstar.load_snapshot(_section(sections, "hearthstar"))
	# The pit first: it rebuilds the pit for the saved ice to load into.
	GameSession.pit.load_snapshot(_section(sections, "pit"))
	# No ice section = a fresh pit (an older save whose pit was replaced, see
	# SaveMigrations._migrate_3_to_4).
	if sections.has("ice") and not GameSession.ice.load_snapshot(_section(sections, "ice")):
		return false
	if GameSession.blocks != null:  # older saves have none: no loose blocks
		GameSession.blocks.load_snapshot(_section(sections, "ice_blocks"))
	GameSession.machines.load_snapshot(_section(sections, "machines"))
	GameSession.rumors.load_snapshot(_section(sections, "rumors"))
	if GameSession.collection != null:
		GameSession.collection.load_snapshot(_section(sections, "collection"))
	if GameSession.rappel != null:
		GameSession.rappel.load_snapshot(_section(sections, "rappel"))
	if GameSession.village != null:
		GameSession.village.load_snapshot(_section(sections, "village"))
	if GameSession.cave_ins != null:
		GameSession.cave_ins.load_snapshot(_section(sections, "cave_ins"))
	GameSession.economy.load_snapshot(_section(sections, "economy"))
	GameSession.upgrades.load_snapshot(_section(sections, "upgrades"))
	if GameSession.tool_rack != null:  # older saves have none: an empty rack
		GameSession.tool_rack.load_snapshot(_section(sections, "tool_rack"))
	if GameSession.caves != null:
		GameSession.caves.load_snapshot(_section(sections, "caves"))
	GameSession.inventory.load_snapshot(_section(sections, "inventory"))
	if GameSession.robots != null:  # older saves have none: nothing placed
		GameSession.hopper.load_snapshot(_section(sections, "hopper"))
		GameSession.conveyor.load_snapshot(_section(sections, "conveyor"))
		GameSession.line_machines.load_snapshot(_section(sections, "line_machines"))
		if GameSession.blueprints != null:  # older saves have none: no blueprints
			GameSession.blueprints.load_snapshot(_section(sections, "blueprints"))
		GameSession.robots.load_snapshot(_section(sections, "robots"))
	if GameSession.workers != null:  # older saves have none: no bears, nothing dug
		GameSession.milestones.load_snapshot(_section(sections, "milestones"))
		GameSession.workers.load_snapshot(_section(sections, "workers"))
	if GameSession.day_night != null:  # older saves have none: a fresh morning
		GameSession.day_night.load_snapshot(_section(sections, "day_night"))
	if GameSession.building != null:  # older saves have none: nothing built
		GameSession.building.load_snapshot(_section(sections, "building"))
	GameSession.specimen.load_snapshot(_section(sections, "specimen"))
	GameSession.specimen.recheck_all(GameSession.ice.block)
	return true


## Readable text of the current save data (cheat `save_dump`).
func dump_text() -> String:
	var data: Dictionary = build_save_data()
	var sections: Dictionary = data["sections"]
	var ice: Dictionary = sections["ice"]
	ice["volume"] = "<%d compressed bytes>" % (ice["volume"] as PackedByteArray).size()
	return JSON.stringify(data, "  ")


func _section(sections: Dictionary, key: String) -> Dictionary:
	var value: Variant = sections.get(key, {})
	return value if value is Dictionary else {}


func _on_session_began() -> void:
	_held = false
	_autosave_timer.start()
	GameSession.specimen.specimen_freed.connect(
		func(_d: SpecimenDefinition, _c: float, _b: int) -> void: save_now())


func _quarantine(path: String, reason: String) -> void:
	Log.error(&"save", "Save %s %s; moved to %s" % [path, reason, _files.quarantine(path)])


# Seed of the pit in the save file, 0 if there is none.
func _saved_pit_seed() -> int:
	if _seed_on_disk == 0 and FileAccess.file_exists(save_path()):
		_seed_on_disk = _pit_section(save_path()).get("seed", 0)
	return _seed_on_disk


func _pit_section(path: String) -> Dictionary:
	return _section(_files.read(path).get("sections", {}) as Dictionary, "pit")
