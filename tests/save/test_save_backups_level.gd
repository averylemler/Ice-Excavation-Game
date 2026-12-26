extends TestCase
## Backups through the real pit level: a ruined save loads the backup, a new
## pit keeps the old one.

var level: Node3D = null


func before_each() -> void:
	SaveService.save_dir = "user://test_save_level"
	_wipe()
	await _open()
	GameSession.pit.host_start_pit(4242, 0)
	await wait_for_loading_screen(level)


func after_each() -> void:
	await _close()
	_wipe()
	SaveService.save_dir = "user://test_saves"


func test_ruined_save_loads_the_backup_and_says_so() -> void:
	GameSession.economy.host_add_money(111, &"test")
	var money: int = GameSession.economy.get_money()
	check(SaveService.save_now() and SaveService.save_now(), "saved twice: a save and a backup")
	await _close()
	var file: FileAccess = FileAccess.open(SaveService.save_path(), FileAccess.WRITE)
	file.store_string("the power went out")
	file.close()
	check(SaveService.has_save(), "Continue is still offered")
	await _open()
	await wait_for_loading_screen(level)
	check_eq(GameSession.pit.seed, 4242, "the same pit")
	check_eq(GameSession.economy.get_money(), money, "with its money")
	check(SaveService.loaded_backup_at != "", "known to be a backup")
	check(FileAccess.file_exists(SaveService.save_path() + ".bad"), "the ruined file is kept to look at")
	check(SaveService.save_now(), "and saving works again")


func test_new_pit_keeps_the_old_save() -> void:
	GameSession.economy.host_add_money(111, &"test")
	var money: int = GameSession.economy.get_money()
	SaveService.save_now()
	GameSession.pit.host_start_pit(777, 0)
	await wait_for_loading_screen(level)
	SaveService.save_now()
	var list: Array[Dictionary] = SaveService.backups()
	check_eq(list.size(), 1, "the old pit is kept")
	check_eq(list[0]["money"], money, "as it was saved")
	check(not SaveService.restore_backup(list[0]["path"] as String), "never while a pit is open")
	await _close()
	check(SaveService.restore_backup(list[0]["path"] as String), "but from the title screen")
	await _open()
	await wait_for_loading_screen(level)
	check_eq(GameSession.pit.seed, 4242, "back in the old pit")


func _open() -> void:
	level = (load("res://levels/pit_site.tscn") as PackedScene).instantiate() as Node3D
	tree.root.add_child(level)
	await wait_frames(4)


func _close() -> void:
	if level != null:
		level.queue_free()
		level = null
		await wait_frames(3)


func _wipe() -> void:
	for file: String in DirAccess.get_files_at(SaveService.save_dir):
		DirAccess.remove_absolute(SaveService.save_dir.path_join(file))
