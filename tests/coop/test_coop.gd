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
