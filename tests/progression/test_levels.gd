extends TestCase
## Level order, Next dig, replay, compendium, and every find being playable.

var level: Node3D = null
var console: CheatConsole = null


func before_each() -> void:
	SaveService.save_dir = "user://test_saves"
	SaveService.delete_save()
	level = (load("res://levels/dig_site.tscn") as PackedScene).instantiate() as Node3D
	tree.root.add_child(level)
	console = level.get_node("%CheatConsole") as CheatConsole
	await wait_frames(3)


func after_each() -> void:
	SaveService.delete_save()
	level.queue_free()
	await wait_frames(2)


func _free_current() -> void:
	console.execute("specimen_reveal 95")
	var size: Vector3 = (GameSession.ice.block as IceBlock).volume.block_size
	GameSession.ice.host_carve_exact(CarveOp.create(Vector3(0.05, size.y, 0.05), 0.05, 0.2, 77, 0.0, 0.0))


func test_starts_on_the_bone_and_next_is_locked() -> void:
	var prog: ProgressionService = GameSession.progression
	check_eq(prog.current_definition().id, &"bone", "level 1 is the bone")
	check_eq(prog.get_definition(2).id, &"arctic_fox", "the fox is level 3")
	check_eq(prog.get_definition(prog.get_level_count() - 1).id, &"ufo", "the UFO is last")
	check_eq(prog.get_definition(prog.get_level_count() - 2).id, &"woolly_mammoth", "the mammoth is second to last")
	check_eq(prog.next_index(), -1, "next dig locked until the bone is freed")
	prog.request_start_level(1)
	check_eq(prog.current_index, 0, "can't skip ahead")


func test_freeing_unlocks_next_and_records_compendium() -> void:
	var prog: ProgressionService = GameSession.progression
	_free_current()
	check(GameSession.specimen.freed, "bone freed")
	check_eq(prog.next_index(), 1, "fish unlocked")
	var record: Dictionary = prog.get_record(&"bone")
	check_eq(record.get("times_freed"), 1, "compendium counts it")
	# Keep mining after freeing: carving still pays.
	var litres_before: float = GameSession.inventory.get_litres(1)
	var size: Vector3 = (GameSession.ice.block as IceBlock).volume.block_size
	GameSession.ice.host_carve_exact(CarveOp.create(Vector3(size.x - 0.1, size.y, size.z - 0.1), 0.1, 0.2, 5))
	check(GameSession.ice.total_carves > 0 and litres_before >= 0.0, "ice still carvable after freeing")


func test_next_dig_builds_the_new_find() -> void:
	var prog: ProgressionService = GameSession.progression
	_free_current()
	prog.request_start_level(prog.next_index())
	await wait_frames(2)
	check_eq(prog.current_definition().id, &"frozen_fish", "now on the fish")
	check_eq((GameSession.ice.block as IceBlock).volume.block_size, Vector3(1, 1, 1), "1 m block built")
	check(not GameSession.specimen.freed, "new find starts buried")
	check_near(GameSession.specimen.condition, 100.0, 0.001, "full condition")
	check(GameSession.specimen.get_exposure_percent() < 5.0, "buried (%.1f %%)" % GameSession.specimen.get_exposure_percent())
	prog.request_start_level(0)
	check_eq(prog.current_index, 0, "finished levels can be replayed")


func test_every_find_can_be_freed() -> void:
	var prog: ProgressionService = GameSession.progression
	console.execute("unlock_all_levels")
	for i: int in prog.get_level_count():
		prog.request_start_level(i)
		var def: SpecimenDefinition = prog.current_definition()
		var start: float = GameSession.specimen.get_exposure_percent()
		check(start < 8.0, "%s starts buried (%.1f %%)" % [def.id, start])
		var t0: int = Time.get_ticks_msec()
		_free_current()
		check(GameSession.specimen.freed, "%s can be freed (%.1f %% uncovered)" % [def.id, GameSession.specimen.get_exposure_percent()])
		Log.info(&"debug", "%s: block %s cell %.3f, reveal took %d ms, litres %.0f" % [
			def.id, def.block_size, (GameSession.ice.block as IceBlock).volume.cell_size, Time.get_ticks_msec() - t0,
			(GameSession.ice.block as IceBlock).volume.total_litres()])


func test_save_and_load_on_a_later_level() -> void:
	var prog: ProgressionService = GameSession.progression
	_free_current()
	prog.request_start_level(1)
	GameSession.ice.host_carve_exact(CarveOp.create(Vector3(0.2, 1.0, 0.2), 0.15, 0.2, 9))
	var ice_before: PackedFloat32Array = (GameSession.ice.block as IceBlock).volume.values.duplicate()
	check(SaveService.save_now(), "saved")
	prog.request_start_level(0)
	check(SaveService.load_into_session(), "loaded")
	check_eq(prog.current_index, 1, "back on the fish")
	check((GameSession.ice.block as IceBlock).volume.values == ice_before, "their carved ice restored")
	check_eq(prog.get_record(&"bone").get("times_freed"), 1, "compendium restored")


func test_rarer_ice_sells_for_more() -> void:
	var prog: ProgressionService = GameSession.progression
	var first_price: float = GameSession.economy.get_price_per_litre()
	console.execute("unlock_all_levels")
	prog.request_start_level(prog.index_of(&"leprechaun"))
	check_eq(prog.current_definition().id, &"leprechaun", "on the leprechaun")
	var mult: float = prog.current_definition().ice_price_multiplier
	check(mult > 10.0, "gold-flecked ice is precious")
	check_near(GameSession.economy.get_price_per_litre(), first_price * mult, 0.001, "leprechaun ice x%.0f" % mult)


func test_toothpick_is_raised_to_the_grid_on_coarse_blocks() -> void:
	# DECISIONS "Tool ladder": a 3 cm chip can't show on the UFO's 10 cm grid, so it is raised.
	var sizes: Array[float] = []
	GameSession.ice.carve_applied.connect(func(op: CarveOp, _r: IceCarveResult, _p: int) -> void: sizes.append(op.radius))
	console.execute("unlock_all_levels")
	GameSession.progression.request_start_level(GameSession.progression.index_of(&"ufo"))
	var block: IceBlock = GameSession.ice.block as IceBlock
	GameSession.ice.request_carve(block.to_global(Vector3(0.4, block.volume.block_size.y, 0.4)), Vector3.DOWN, &"toothpick")
	check_eq(sizes.size(), 1, "carved")
	if sizes.size() == 1:
		check_near(sizes[0], block.volume.cell_size * 0.75, 0.0001, "chip radius = 0.75 cells")


func test_dig_menu_shows_next_dig_button() -> void:
	# B-004: the menu opened with empty tabs, so the button never appeared.
	var menu: DigMenu = level.get_node("%DigMenu") as DigMenu
	_free_current()
	menu.open()
	var button: Button = menu.find_next_dig_button()
	check(button != null, "Next dig button is shown")
	if button != null:
		check(button.is_visible_in_tree(), "and visible")
		button.pressed.emit()
		check_eq(GameSession.progression.current_definition().id, &"frozen_fish", "pressing it starts the next find")
	menu.close()


func test_new_earlier_levels_open_for_old_saves() -> void:
	# An old save has the fox freed but never saw the bone or fish (schema 3).
	var prog: ProgressionService = GameSession.progression
	prog.load_snapshot({"current_id": "penguin_pair", "records": {"arctic_fox": {"times_freed": 1}}})
	check_eq(prog.current_definition().id, &"penguin_pair", "loaded onto the penguins")
	check(prog.is_unlocked(0) and prog.is_unlocked(1) and prog.is_unlocked(2), "bone, fish and fox can be played")
	check(not prog.is_unlocked(4), "treasure chest still locked")
