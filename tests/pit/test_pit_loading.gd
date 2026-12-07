extends TestCase
## Loading screen while a new pit is built.

var level: Node3D = null


func before_each() -> void:
	SaveService.save_dir = "user://test_saves"
	level = (load("res://levels/pit_site.tscn") as PackedScene).instantiate() as Node3D
	tree.root.add_child(level)
	await wait_frames(3)


func after_each() -> void:
	SaveService.delete_save()
	level.queue_free()
	await wait_frames(2)


func test_new_pit_shows_loading_screen_first() -> void:
	var screen: LoadingScreen = level.get_node("%LoadingScreen") as LoadingScreen
	var events: Array[String] = []
	GameSession.pit.pit_loading.connect(func() -> void: events.append("loading"))
	GameSession.pit.pit_started.connect(func(_s: int, _f: bool) -> void: events.append("started"))
	var old_seed: int = GameSession.pit.seed
	GameSession.pit.request_new_pit()
	check_eq(events, ["loading"] as Array[String], "loading announced, pit not built yet")
	check(screen.is_open(), "loading screen up before the build")
	await wait_frames(PitService.LOADING_FRAMES + 1)
	check_eq(events, ["loading", "started"] as Array[String], "pit built a couple of frames later")
	check(GameSession.pit.seed != old_seed, "a new seed")
	(GameSession.ice.block as PitTerrain).rebuild_all_now()
	for i: int in 120:
		if not screen.is_open():
			break
		await wait_frames(1)
	check(not screen.is_open(), "screen closes once the ice is meshed")


func test_exact_seed_cancels_a_waiting_new_pit() -> void:
	GameSession.pit.request_new_pit()
	GameSession.pit.host_start_pit(777)
	await wait_frames(PitService.LOADING_FRAMES + 2)
	check_eq(GameSession.pit.seed, 777, "the waiting random pit gave up")
