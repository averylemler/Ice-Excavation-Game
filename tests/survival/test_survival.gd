extends TestCase
## Dying and sleeping (Avery): a night without a jacket freezes you to death
## outside the tent, death shows the game-over card and holds saves so the
## last save is the way back, co-op players wake up at camp instead, and
## the sleeping bag in the tent sleeps the night away (a fresh sunrise and a
## save). Cave-in deaths are tested in tests/caves/test_caves.gd.

var level: Node3D = null
var player: PlayerController = null
var cold: ColdMeter = null
var survival: PitSiteSurvival = null
var clock: DayNightService = null


func before_each() -> void:
	SaveService.save_dir = "user://test_saves"
	SaveService.delete_save()
	level = (load("res://levels/pit_site.tscn") as PackedScene).instantiate() as Node3D
	tree.root.add_child(level)
	await wait_frames(3)
	GameSession.pit.host_start_pit(4242)
	player = level.find_children("*", "PlayerController", true, false)[0] as PlayerController
	cold = (level.get_node("Hazards") as PitSiteHazards).cold
	survival = level.get_node("Survival") as PitSiteSurvival
	clock = GameSession.day_night
	await wait_for_loading_screen(level)


func after_each() -> void:
	tree.paused = false
	SaveService.delete_save()
	level.queue_free()
	await wait_frames(2)


func test_nights_without_a_jacket_are_cold_except_in_the_tent() -> void:
	player.teleport_to(survival.bag.global_position + Vector3(4.0, 0.3, 4.0))
	await wait_frames(2)
	check_eq(cold.drain_now(), 0.0, "no cold at the surface by day")
	clock.request_set_time(1000.0)
	check(clock.is_night(), "night")
	check(cold.night_is_deadly(), "no jacket at night is deadly")
	check_near(cold.drain_now(), cold.config.night_drain, 0.001, "the night drains warmth outside")
	var minutes: float = cold.config.max_warmth / cold.config.night_drain / 60.0
	check(minutes > 2.0 and minutes < clock.config.night_seconds / 60.0, "a few minutes to freeze (%.1f min)" % minutes)
	player.teleport_to(survival.bag.global_position + Vector3(0.4, 0.3, 0.0))
	await wait_frames(2)
	check(cold.sheltered(), "in the tent")
	check_eq(cold.drain_now(), 0.0, "warm in the tent")
	player.teleport_to(survival.bag.global_position + Vector3(4.0, 0.3, 4.0))
	await wait_frames(2)
	GameSession.upgrades.host_unlock(&"insulated_jacket")
	check(not cold.night_is_deadly(), "the jacket keeps the night out")
	check_eq(cold.drain_now(), 0.0, "no night cold with a jacket")


func test_freezing_at_night_is_game_over_and_holds_saves() -> void:
	SaveService.save_now()
	var saved: String = FileAccess.get_file_as_string(SaveService.save_path())
	var saved_time: int = FileAccess.get_modified_time(SaveService.save_path())
	player.teleport_to(survival.bag.global_position + Vector3(4.0, 0.3, 4.0))
	clock.request_set_time(1000.0)
	cold.config.freeze_seconds = 0.1
	cold.set_warmth(0.0)
	await tree.create_timer(0.4).timeout
	cold.config.freeze_seconds = 6.0
	check(survival.death.dead, "froze to death")
	check_eq(survival.death.cause, &"cold", "the cold did it")
	check(survival.game_over.is_open(), "game-over card")
	check_eq(survival.game_over.button_texts(), PackedStringArray(["Load last save", "Quit to the title screen"]),
			"alone: back to the last save")
	check(tree.paused, "the world stops")
	check(SaveService.saves_held(), "saves are held")
	check(not SaveService.save_now(), "nothing is saved after death")
	check_eq(FileAccess.get_modified_time(SaveService.save_path()), saved_time, "the last save is untouched")
	check(saved.length() >= 0, "save read")
	check(not player.input_enabled, "no walking around dead")


func test_deep_freeze_by_day_still_sends_you_to_camp() -> void:
	cold.config.freeze_seconds = 0.1
	player.teleport_to(Vector3(0.0, -10.0, 0.0))
	cold.set_warmth(0.0)
	await tree.create_timer(0.4).timeout
	cold.config.freeze_seconds = 6.0
	check(not survival.death.dead, "by day freezing is not deadly")
	check(player.global_position.y > -1.0, "back at camp")


func test_coop_players_wake_up_at_camp() -> void:
	survival.game_over.open("You froze to death", "", false, true, Color.BLACK, 0.01)
	check_eq(survival.game_over.button_texts(), PackedStringArray(["Wake up at camp"]), "co-op: wake up at camp")
	survival.death.dead = true
	survival.game_over.wake_pressed.emit()
	check(not survival.death.dead, "alive again")
	check(not survival.game_over.is_open(), "card closed")
	check_near(cold.warmth, cold.config.max_warmth, 0.01, "warm again")


func test_sleeping_bag_sleeps_through_the_night() -> void:
	var sleep: SleepService = GameSession.sleep
	check(sleep != null, "the level has a sleep service")
	check(survival.bag.is_inside_tree(), "a sleeping bag in the tent")
	check(survival.bag.prompt.contains("sleep"), "press E to sleep")
	var tent: Node3D = level.get_node("Props/Camp/Tent") as Node3D
	var off: Vector3 = survival.bag.global_position - tent.global_position
	check(Vector2(off.x, off.z).length() < 1.0, "the bag lies inside the tent")
	survival.bag.interact()
	await wait_frames(2)
	check(not sleep.is_asleep() and not survival.sleep_view.is_open(), "no sleeping by day")
	var paid: Array[bool] = []
	clock.day_started.connect(func(_d: int, fresh: bool) -> void: paid.append(fresh))
	clock.request_set_time(1000.0)
	cold.set_warmth(20.0)
	survival.bag.interact()
	check(survival.sleep_view.is_open(), "the screen goes dark")
	await tree.create_timer(survival.CONFIG.fade_seconds + 0.5).timeout
	check_eq(clock.day(), 2, "it is the next day")
	check(clock.time_of_day() < 5.0, "at sunrise (%.1f s)" % clock.time_of_day())
	check(paid.has(true), "a fresh sunrise (bears get paid)")
	check(SaveService.has_save(), "sleeping saves the game")
	check(not sleep.is_asleep(), "everyone is awake")
	check_near(cold.warmth, cold.config.max_warmth, 0.01, "warm after a night's sleep")
	await tree.create_timer(survival.CONFIG.morning_hold_seconds + survival.CONFIG.fade_seconds + 0.3).timeout
	check(not survival.sleep_view.is_open(), "the screen comes back")
	check(player.input_enabled, "and you can walk again")
	clock.request_set_time(1000.0)
	(level.get_node("%CheatConsole") as CheatConsole).execute("sleep")
	await tree.create_timer(survival.CONFIG.fade_seconds + 0.5).timeout
	check_eq(clock.day(), 3, "the sleep cheat works too")
