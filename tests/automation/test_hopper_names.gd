extends TestCase
## Hopper names and picking a hauler's hopper (Avery): hoppers are called
## "Hopper 1", "Hopper 2", ... in build order, players rename them (from the
## bear list or by right-clicking the hopper), and each hauler brings its
## ice to the hopper picked for it.

var level: Node3D = null
var workers: WorkerService = null
var hopper: HopperService = null
var terrain: PitTerrain = null


func before_each() -> void:
	SaveService.save_dir = "user://test_saves"
	SaveService.delete_save()
	PitLaunch.new_pit_size = 0
	level = (load("res://levels/pit_site.tscn") as PackedScene).instantiate() as Node3D
	tree.root.add_child(level)
	await wait_for_loading_screen(level)
	workers = GameSession.workers
	hopper = GameSession.hopper
	terrain = GameSession.ice.block as PitTerrain
	_build_hopper(PI)
	_build_hopper(PI * 0.9)


func after_each() -> void:
	SaveService.delete_save()
	level.queue_free()
	await wait_frames(2)


# Builds a hopper on the snow 4 m outside the rim at `angle`.
func _build_hopper(angle: float) -> void:
	var pit: PitConfig = GameSession.pit.config
	var flat: Vector2 = PitOutline.centre(pit) + Vector2(cos(angle), sin(angle)) * (PitOutline.radius_at(pit, angle) + 4.0)
	hopper.host_build(terrain.to_global(Vector3(flat.x, terrain.surface_y(), flat.y)), 0.0)


# A hauler (bear 0) and a digger (bear 1) with a pile to fetch.
func _hire_crew() -> void:
	var village: VillageService = GameSession.village
	while not workers.hire_unlocked() and not village.waits_for_deeper_ice() and not village.is_complete():
		village.host_add_sale(village.needed(), 1)
	GameSession.economy.host_add_money(5000, &"test")
	workers.request_hire()
	workers.request_hire()
	workers.request_assign(0, WorkerService.Role.HAULER)
	workers.request_assign(1, WorkerService.Role.DIGGER)
	for i: int in 3:
		workers._apply_dig(1, 1.0e9)


func _run_trip() -> void:
	var t: float = 0.0
	workers.haulers._process(WorkerHaulers.LOOK_SECONDS)
	workers.haulers.finish_plans()
	check(not workers.haulers.trip(0).is_empty(), "the hauler set out")
	while not workers.haulers.trip(0).is_empty() and t < 300.0:
		workers.haulers._process(0.25)
		t += 0.25


func _held(index: int) -> float:
	var held: float = hopper.hoppers[index]["litres"]
	return held


func _automation() -> PitSiteAutomation:
	return level.get_node("Automation") as PitSiteAutomation


# The heading on hopper `id`'s sign in the world.
func _sign(id: int) -> String:
	var sign: SignTag = _automation().yard_view._bodies["h:%d" % id]["sign"]
	return sign.text.get_slice("\n", 0)


func _press(key: Key, letter: String = "") -> void:
	var event: InputEventKey = InputEventKey.new()
	event.keycode = key
	event.physical_keycode = key
	event.unicode = letter.unicode_at(0) if letter != "" else 0
	event.pressed = true
	tree.root.push_input(event)


func test_named_in_build_order_and_renamed() -> void:
	check_eq(hopper.names.name_of(1), "Hopper 1", "first built")
	check_eq(hopper.names.name_of(2), "Hopper 2", "second built")
	check_eq(_sign(2), "Hopper 2", "its sign shows it")
	hopper.names.request_rename(1, "  Deep\nend  ")
	check_eq(hopper.names.name_of(1), "Deep end", "renamed, on one line")
	check_eq(_sign(1), "Deep end", "the sign follows")
	hopper.names.request_rename(2, "x".repeat(200))
	check_eq(hopper.names.name_of(2).length(), hopper.config.hopper_name_max, "long names are cut")
	hopper.names.request_rename(2, "   ")
	check_eq(hopper.names.name_of(2), "Hopper 2", "an empty name gives its number back")
	_build_hopper(PI * 1.1)
	check_eq(hopper.names.name_of(3), "Hopper 3", "the next one counts on")


func test_hauler_brings_ice_to_the_picked_hopper() -> void:
	_hire_crew()
	workers.request_haul_to(0, 2)
	_run_trip()
	check(_held(1) > 0.0, "Hopper 2 got the ice (%.0f L)" % _held(1))
	check_near(_held(0), 0.0, 0.001, "Hopper 1 got none")
	workers.request_assign(0, WorkerService.Role.HAULER)
	check_eq(workers.haul_hopper(0), 2, "pressing its job again keeps the pick")
	workers.request_haul_to(0, 9)
	check_eq(workers.haul_hopper(0), 2, "a hopper that isn't there is refused")
	hopper._set_one(2, hopper.config.hopper_capacity, HopperService.Mode.HOLD)
	var money: int = GameSession.economy.get_money()
	workers._apply_dig(1, 1.0e9)
	_run_trip()
	check_near(_held(0), 0.0, 0.001, "a full hopper's ice doesn't go to another hopper")
	check(GameSession.economy.get_money() > money, "it is sold instead")
	workers.request_haul_to(0, HopperNames.NO_HOPPER)
	check_eq(workers.drop_world(0), workers.shop_world(), "back to the bear shop")


func test_names_and_picks_are_saved_and_older_saves_load() -> void:
	_hire_crew()
	hopper.names.request_rename(2, "North")
	workers.request_haul_to(0, 2)
	var hoppers_saved: Dictionary = hopper.get_snapshot()
	var bears_saved: Dictionary = workers.get_snapshot()
	hopper.reset_for_new_pit()
	check_eq(workers.haul_hopper(0), HopperNames.NO_HOPPER, "no hoppers: haulers use the shop")
	check_eq(hopper.names.name_of(2), "Hopper 2", "a new pit starts its names again")
	hopper.load_snapshot(hoppers_saved)
	workers.load_snapshot(bears_saved)
	check_eq(hopper.names.name_of(2), "North", "name loaded")
	check_eq(workers.haul_hopper(0), 2, "pick loaded")
	hoppers_saved.erase("names")
	var old_bears: Array = bears_saved["bears"]
	for bear: Dictionary in old_bears:
		bear.erase("hopper_id")
		bear["to_hopper"] = true
	hopper.load_snapshot(hoppers_saved)
	workers.load_snapshot(bears_saved)
	check_eq(hopper.names.name_of(2), "Hopper 2", "a save from before names")
	check_eq(workers.haul_hopper(0), 1, "\"to the hopper\" meant the first one")


func test_bear_list_picks_and_renames() -> void:
	_hire_crew()
	var roster: BearRoster = _automation().roster
	var box: HopperRenameBox = _automation().rename_box
	roster.open(0)
	await wait_frames(2)
	var picker: OptionButton = roster._list.get_child(0).find_child("HaulTo", true, false) as OptionButton
	var items: PackedStringArray = []
	for i: int in picker.item_count:
		items.append(picker.get_item_text(i))
	check_eq(items, PackedStringArray(["Bear shop", "Hopper 1", "Hopper 2"]), "the choices")
	workers._apply_dig(1, 1.0e9)
	await wait_frames(2)
	check(is_instance_valid(picker), "a digger's bite doesn't rebuild the list under the mouse")
	picker.item_selected.emit(2)
	check_eq(workers.haul_hopper(0), 2, "picked Hopper 2")
	await wait_frames(2)
	(roster._hopper_row.get_child(2) as Button).pressed.emit()
	check(box.is_open(), "a click on a hopper's name opens the rename box")
	await wait_frames(2)
	for letter: String in ["B", "i", "g"]:
		_press(OS.find_keycode_from_string(letter.to_upper()), letter)
	_press(KEY_ENTER)
	await wait_frames(2)
	check_eq(hopper.names.name_of(2), "Big", "typed over the old name, Enter keeps it")
	check(not box.is_open() and roster.is_open(), "back in the bear list")
	picker = roster._list.get_child(0).find_child("HaulTo", true, false) as OptionButton
	check_eq(picker.text, "Big", "the hauler's row shows the new name")
	box.open(1)
	_press(KEY_X, "x")
	_press(KEY_ESCAPE)
	await wait_frames(2)
	check_eq(hopper.names.name_of(1), "Hopper 1", "Esc keeps the old name")
	check(not box.is_open() and roster.is_open(), "Esc only closes the rename box")
	roster.close()


func test_right_click_aims_at_a_hopper() -> void:
	var player: PlayerController = tree.get_first_node_in_group(&"players") as PlayerController
	if player == null:
		player = level.get_node("Players/1") as PlayerController
	var placer: WorkerPlacer = player.get_node("WorkerPlacer") as WorkerPlacer
	var at: Vector3 = hopper.hoppers[1]["pos"]
	var pit: Vector2 = PitOutline.centre(GameSession.pit.config)
	var inward: Vector3 = terrain.to_global(Vector3(pit.x, terrain.surface_y(), pit.y)) - at
	inward.y = 0.0
	player.teleport_to(at + inward.normalized() * 3.0 + Vector3.UP * 0.1)  # on the pit's side: the museum may stand behind it
	await wait_frames(3)
	player.camera.look_at(at + Vector3.UP * 1.3)
	await tree.physics_frame
	check_eq(placer.aimed_hopper(), 2, "looking at Hopper 2")
	placer.hopper_rename_requested.emit(placer.aimed_hopper())
	check(_automation().rename_box.is_open(), "right-click opens its rename box")
	check(not player.input_enabled, "no walking while typing")
	_automation().rename_box.close()
	check(player.input_enabled, "walking again")
