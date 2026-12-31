extends TestCase
## Safe writing, backups and going back (features/save/save_files.gd).

const DIR: String = "user://test_save_files"

var files: SaveFiles = null


func before_each() -> void:
	_wipe()
	files = SaveFiles.new(DIR, "pit_1")


func after_each() -> void:
	_wipe()


func test_saves_in_a_row_make_one_backup() -> void:
	for money: int in [1, 2, 3]:
		check(files.write(_save(money, 7), SaveFiles.Keep.WHEN_DUE), "saved")
	check_eq(_money(files.main_path()), 3, "the newest save is the save")
	check_eq(files.backups().size(), 1, "the next backup waits its minutes")
	check(not FileAccess.file_exists(files.main_path() + ".tmp"), "nothing left over")


func test_backups_shift_and_the_oldest_goes() -> void:
	var kept: int = SaveFiles.CONFIG.backups_kept
	for money: int in range(1, kept + 4):
		files.write(_save(money, 7), SaveFiles.Keep.AS_BACKUP)
	check_eq(files.backups().size(), kept, "only so many are kept")
	check_eq(files.backups()[0]["money"], kept + 2, "newest first")
	check_eq(files.load_order().size(), kept + 1, "the save, then its backups")


func test_new_pit_keeps_the_old_one() -> void:
	files.write(_save(500, 7), SaveFiles.Keep.WHEN_DUE)
	files.write(_save(600, 7), SaveFiles.Keep.WHEN_DUE)
	files.write(_save(0, 8), SaveFiles.Keep.AS_OLD_PIT)
	var list: Array[Dictionary] = files.backups()
	check_eq(list.size(), 1, "the replaced pit is kept, its backups are not")
	check_eq(list[0]["kind"], SaveFiles.OLD_PIT, "as an old pit")
	check_eq(list[0]["money"], 600, "with its last save")
	check_eq(files.load_order().size(), 1, "a damaged save never loads a different pit")


func test_restore_can_be_undone() -> void:
	files.write(_save(500, 7), SaveFiles.Keep.WHEN_DUE)
	files.write(_save(0, 8), SaveFiles.Keep.AS_OLD_PIT)
	check(files.restore(files.backup_path(SaveFiles.OLD_PIT, 1)), "went back to the old pit")
	check_eq(_money(files.main_path()), 500, "it is the save now")
	check(files.restore(files.backup_path(SaveFiles.OLD_PIT, 1)), "and back again")
	check_eq(_money(files.main_path()), 0, "the new pit was kept too")


func test_broken_files_read_as_nothing() -> void:
	DirAccess.make_dir_recursive_absolute(DIR)
	for text: String in ["", "broken", "0000000000000000000000"]:
		var file: FileAccess = FileAccess.open(files.main_path(), FileAccess.WRITE)
		file.store_string(text)
		file.close()
		check(files.read(files.main_path()).is_empty(), "broken file refused: '%s'" % text)
	check(not files.restore(files.main_path()), "a broken file can't be restored")


func test_backup_button_text() -> void:
	check_eq(BackupList.when("2026-12-26T21:05:10"), "Dec 26, 9:05 PM", "evening")
	check_eq(BackupList.when("2026-01-02T00:30:00"), "Jan 2, 12:30 AM", "midnight")
	check_eq(BackupList.when(""), "Unknown date", "very old saves have no date")


func _save(money: int, pit_seed: int) -> Dictionary:
	return {"schema_version": SaveMigrations.CURRENT_SCHEMA, "saved_at": "2026-12-26T10:00:00",
		"sections": {"economy": {"money": money}, "pit": {"seed": pit_seed, "size": 1}}}


func _money(path: String) -> int:
	var sections: Dictionary = files.read(path)["sections"]
	return (sections["economy"] as Dictionary)["money"]


func _wipe() -> void:
	for file: String in DirAccess.get_files_at(DIR):
		DirAccess.remove_absolute(DIR.path_join(file))
