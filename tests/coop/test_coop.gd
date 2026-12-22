extends TestCase
## Co-op hosting and leaving in one game (the two-game test is tools/lan_test.sh).

var level: Node3D = null
var coop: CoopService = null


func before_each() -> void:
	SaveService.save_dir = "user://test_saves"
	SaveService.delete_save()
	level = (load("res://levels/pit_site.tscn") as PackedScene).instantiate() as Node3D
	tree.root.add_child(level)
	await wait_frames(3)
	coop = level.get_node("%CoopService") as CoopService


func after_each() -> void:
	if Net.is_online():
		Net.leave("test over")
	SaveService.delete_save()
	level.queue_free()
	await wait_frames(2)


func test_host_and_leave_keeps_your_dig() -> void:
	GameSession.economy.host_add_money(42, &"cheat")
	coop.request_host()
	check(Net.is_online() and Net.is_host(), "hosting a co-op game")
	check_eq(Net.get_backend_name(), "enet", "on the LAN backend")
	check(coop.status.begins_with("Hosting"), "status says hosting (%s)" % coop.status)
	coop.request_leave()
	await wait_frames(2)
	check(not Net.is_online() and Net.is_host(), "back to playing alone")
	check_eq(GameSession.economy.get_money(), 42, "money kept")
	check(level.get_node_or_null("Players/1") != null, "your player is still there")


# Joining takes your own player away and the host sends a new one (BUGS B-046).
func test_a_new_local_player_gets_a_working_headlamp_and_builder() -> void:
	var lamp: Headlamp = (level.get_node("Hazards") as PitSiteHazards).headlamp
	var automation: PitSiteAutomation = level.get_node("Automation") as PitSiteAutomation
	var old: PlayerController = level.get_node("Players/1") as PlayerController
	coop._clear_local_players()
	await wait_frames(3)
	check(not is_instance_valid(old), "the old player is gone")
	check(is_instance_valid(lamp), "the headlamp outlives it")
	check(automation.placer() == null, "the builder went with it")
	(level.get_node("%PlayerSpawner") as PlayerSpawner)._host_spawn(1)
	var player: PlayerController = level.get_node("Players/1") as PlayerController
	player.teleport_to(Vector3(2.0, 0.1, 3.0))
	await wait_frames(3)
	check(lamp.global_position.distance_to(player.camera.global_position) < 0.2, "the headlamp follows the new player")
	check(automation.placer() != null and automation.placer()._player == player, "the new player has a builder")
	check(automation.placer().take_downs.has(&"building_index"), "... that can take down hole covers and bridges")
	check(player.get_node_or_null("Tether") != null, "the last piece of gear is there: setup ran to the end")


func test_pit_menu_has_a_coop_tab() -> void:
	var menu: PitMenu = level.get_node("%PitMenu") as PitMenu
	menu.open()
	var tab: Node = menu.find_child("Co-op", true, false)
	check(tab is CoopTab, "Co-op tab exists")
	var texts: PackedStringArray = PackedStringArray()
	for b: Node in tab.find_children("*", "Button", true, false):
		texts.append((b as Button).text)
	check(texts.has("Host on LAN") and texts.has("Join") and texts.has("Host on Steam") and texts.has("Invite friends"), "Steam and LAN buttons (%s)" % ", ".join(texts))
	menu.close()


func test_join_while_hosting_is_ignored() -> void:
	coop.request_host()
	coop.request_join("127.0.0.1")
	check(Net.is_host(), "still the host")
	check(level.get_node_or_null("Players/1") != null, "your player was not removed")


func test_version_code_is_stable_and_shown() -> void:
	var code: String = CoopService.content_fingerprint()
	check_eq(code.length(), 8, "an 8-character code (%s)" % code)
	check_eq(CoopService.content_fingerprint(), code, "same code every time")
	var tab: CoopTab = level.find_child("Co-op", true, false) as CoopTab
	check(tab != null, "Co-op tab")
	var shown: bool = false
	for label: Node in tab.find_children("*", "Label", true, false):
		shown = shown or (label as Label).text.contains(code)
	check(shown, "the Co-op tab shows the version code")


func test_host_refuses_another_version() -> void:
	coop._rpc_refuse("deadbeef")
	await wait_frames(2)
	check(coop.status.contains("different version"), "the friend is told why (%s)" % coop.status)
	check(not Net.is_online(), "and is not in a game")


func test_title_screen_host_request_hosts_once_the_pit_is_up() -> void:
	level.queue_free()
	await wait_frames(2)
	PitLaunch.coop_request = "host"
	level = (load("res://levels/pit_site.tscn") as PackedScene).instantiate() as Node3D
	tree.root.add_child(level)
	coop = level.get_node("%CoopService") as CoopService
	var t0: int = Time.get_ticks_msec()
	while not Net.is_online() and Time.get_ticks_msec() - t0 < 60000:
		await wait_frames(1)
	check(Net.is_online() and Net.is_host(), "hosting after the pit was built")
	check(GameSession.pit.seed != 0, "with a pit")
	check_eq(PitLaunch.coop_request, "", "the request is used once")


func test_title_screen_has_a_coop_menu() -> void:
	var title: TitleScreen = (load("res://levels/title_screen.tscn") as PackedScene).instantiate() as TitleScreen
	tree.root.add_child(title)
	await wait_frames(1)
	var texts: PackedStringArray = PackedStringArray()
	for b: Node in title.find_children("*", "Button", true, false):
		texts.append((b as Button).text)
	check(texts.has("Co-op with a friend"), "Co-op button (%s)" % ", ".join(texts))
	check(texts.has("Join"), "Join button")
	check(not title.find_children("*", "LineEdit", true, false).is_empty(), "address box")
	title.queue_free()
