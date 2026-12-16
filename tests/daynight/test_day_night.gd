extends TestCase
## The day and night cycle: 12 min of day then 12 of night, darkness fades
## over twilight, sunrise and sunset fire once each, a jump (cheat, load)
## fires no sunrise, bears are paid at sunrise, the clock is saved, and the
## sky and the headlamp follow it. See DECISIONS "Day and night".

var level: Node3D = null
var clock: DayNightService = null


func before_each() -> void:
	SaveService.save_dir = "user://test_saves"
	SaveService.delete_save()
	level = (load("res://levels/pit_site.tscn") as PackedScene).instantiate() as Node3D
	tree.root.add_child(level)
	await wait_frames(3)
	GameSession.pit.host_start_pit(4242)
	clock = GameSession.day_night
	await wait_for_loading_screen(level)


func after_each() -> void:
	SaveService.delete_save()
	level.queue_free()
	await wait_frames(2)


func test_twelve_minutes_of_day_and_twelve_of_night() -> void:
	check(clock != null, "the level has a clock")
	check_near(clock.config.day_seconds, 720.0, 0.01, "12 min of day")
	check_near(clock.config.night_seconds, 720.0, 0.01, "12 min of night")
	check_eq(clock.day(), 1, "a new game starts on day 1")
	check(not clock.is_night(), "a new game starts in the morning")
	check_near(clock.darkness_at(360.0), 0.0, 0.001, "noon is light")
	check_near(clock.darkness_at(1080.0), 1.0, 0.001, "midnight is dark")
	check_near(clock.darkness_at(720.0), 0.5, 0.01, "sunset is half way")
	check_near(clock.darkness_at(0.0), 0.5, 0.01, "sunrise is half way")
	check(clock.darkness_at(700.0) > 0.0 and clock.darkness_at(700.0) < 0.5, "dusk fades in")
	clock.request_set_time(30.0)
	check_eq(clock.clock_text(), "06:30", "half a minute after sunrise is half past six (an hour = a minute)")
	clock.request_set_time(720.0)
	check_eq(clock.clock_text(), "18:00", "sunset at six")


func test_sunset_and_sunrise_fire_once() -> void:
	var nights: Array[int] = []
	var days: Array[int] = []
	clock.night_started.connect(func(d: int, fresh: bool) -> void:
		if fresh:
			nights.append(d))
	clock.day_started.connect(func(d: int, fresh: bool) -> void:
		if fresh:
			days.append(d))
	clock.request_set_time(715.0)
	await wait_frames(1)
	clock.request_set_speed(2000.0)
	for i: int in 600:
		await wait_frames(1)
		if not days.is_empty():
			break
	clock.request_set_speed(1.0)
	check_eq(nights.size(), 1, "one sunset")
	check_eq(days, [2] as Array[int], "one sunrise, on day 2")
	check_eq(clock.day(), 2, "day 2")


func test_jumps_fire_no_sunrise_and_the_clock_is_saved() -> void:
	var fresh_days: Array[int] = []
	clock.day_started.connect(func(d: int, fresh: bool) -> void:
		if fresh:
			fresh_days.append(d))
	clock.load_snapshot({"elapsed": 3.0 * clock.cycle_seconds() + 100.0})
	check_eq(clock.day(), 4, "loaded day 4")
	check(fresh_days.is_empty(), "loading fires no sunrise")
	clock.request_set_time(1000.0)
	check(clock.is_night(), "time cheat jumps to the night")
	check_eq(clock.day(), 4, "still day 4")
	check(SaveService.save_now(), "saved")
	clock.load_snapshot({})
	check_eq(clock.day(), 1, "no section = a fresh morning")
	check(SaveService.load_into_session(), "loaded")
	check_eq(clock.day(), 4, "the save kept the day")
	check(clock.is_night(), "the save kept the time")


func test_bears_are_paid_at_sunrise() -> void:
	GameSession.milestones.host_reach(3.5)
	var village: VillageService = GameSession.village
	while not GameSession.workers.hire_unlocked() and not village.waits_for_deeper_ice() and not village.is_complete():
		village.host_add_sale(village.needed(), 1)  # bears need 3 igloos in Bearville
	GameSession.economy.host_add_money(500, &"test")
	GameSession.workers.request_hire()
	check_eq(GameSession.workers.bears.size(), 1, "hired a bear")
	GameSession.economy.host_add_money(100, &"test")
	var money: int = GameSession.economy.get_money()
	await wait_frames(2)
	check_near(GameSession.workers.day_left, clock.seconds_to_sunrise(), 1.0, "pay day is the next sunrise")
	clock.request_set_time(clock.cycle_seconds() - 0.5)
	clock.request_set_speed(20.0)
	for i: int in 600:
		await wait_frames(1)
		if clock.day() == 2:
			break
	await wait_frames(1)
	clock.request_set_speed(1.0)
	check_eq(GameSession.economy.get_money(), money - GameSession.workers.config.daily_fee, "paid at sunrise")


func test_night_darkens_the_sky_and_turns_the_headlamp_on() -> void:
	var sun: DirectionalLight3D = level.get_node("Sun") as DirectionalLight3D
	clock.request_set_time(360.0)
	await wait_frames(3)
	var day_energy: float = sun.light_energy
	var env: Environment = (level.get_node("Environment") as WorldEnvironment).environment
	var sky: ProceduralSkyMaterial = env.sky.sky_material as ProceduralSkyMaterial
	var day_sky: float = sky.sky_top_color.get_luminance()
	clock.request_set_time(1080.0)
	await wait_frames(3)
	check(sun.light_energy < day_energy * 0.5, "the moon is dimmer than the sun")
	check(sky.sky_top_color.get_luminance() < day_sky * 0.5, "the night sky is dark")
	var lamp: Headlamp = level.find_child("Headlamp", true, false) as Headlamp
	if lamp != null:
		await tree.create_timer(1.0).timeout
		check(lamp.debug_lines()[0].contains("on 1.00"), "the headlamp comes on at night")
