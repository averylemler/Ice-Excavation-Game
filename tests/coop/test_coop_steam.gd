extends TestCase
## Steam co-op flow with a fake Steam (tests/networking/fake_steam.gd): make a
## lobby and host in it, invite, list friends, join a friend's lobby.
## Real Steam can't run here; Avery tests it with two Steam accounts.

var level: Node3D = null
var coop: CoopService = null
var fake: FakeSteam = null


func before_each() -> void:
	SaveService.save_dir = "user://test_saves"
	SaveService.delete_save()
	level = (load("res://levels/pit_site.tscn") as PackedScene).instantiate() as Node3D
	tree.root.add_child(level)
	await wait_frames(3)
	coop = level.get_node("%CoopService") as CoopService
	fake = FakeSteam.new()
	FakeSteamPeer.log_lines.clear()


func after_each() -> void:
	if Net.is_online():
		Net.leave("test over")
	Net.steam.use_api(null, Callable())
	SaveService.delete_save()
	level.queue_free()
	await wait_frames(2)


func _use_fake() -> void:
	Net.steam.use_api(fake, func() -> MultiplayerPeer: return FakeSteamPeer.new())


func test_without_plugin_steam_is_unavailable() -> void:
	check(not Net.steam.is_available(), "no Steam in tests")
	coop.request_host_steam()
	await wait_frames(2)
	check(not Net.is_online(), "Host on Steam does nothing without Steam")


func test_steam_not_running() -> void:
	fake.init_status = 2
	_use_fake()
	check(not Net.steam.is_available(), "unavailable when Steam is not running")
	check(Net.steam.unavailable_reason.contains("not running"), "says why (%s)" % Net.steam.unavailable_reason)


func test_host_on_steam_then_invite_and_leave() -> void:
	_use_fake()
	check(Net.steam.is_available(), "fake Steam ready")
	coop.request_host_steam()
	await wait_frames(3)
	check(fake.calls.has("createLobby 1 4"), "friends-only lobby for 4 (%s)" % ", ".join(fake.calls))
	check(Net.is_online() and Net.is_host(), "hosting")
	check_eq(Net.get_backend_name(), "steam", "Steam backend")
	check(FakeSteamPeer.log_lines.has("host 0"), "Steam peer hosts")
	check_eq(fake.getLobbyData(777, "game"), "permafrost_dig", "lobby tagged with this game")
	check_eq(Net.steam.get_member_names().size(), 2, "lobby members listed")
	coop.request_invite()
	check(fake.calls.has("invite 777"), "Steam invite window opened")
	coop.request_leave()
	await wait_frames(2)
	check(fake.calls.has("leaveLobby 777"), "left the Steam lobby")
	check_eq(Net.steam.lobby_id, 0, "no lobby after leaving")
	check(level.get_node_or_null("Players/1") != null, "your player is still there")


func test_friends_playing_list() -> void:
	_use_fake()
	var games: Array[Dictionary] = Net.steam.get_friend_games()
	check_eq(games.size(), 1, "one friend hosting")
	check_eq(SteamLobby.as_int(games[0]["lobby_id"]), FakeSteam.FRIEND_LOBBY, "their lobby")
	fake.friend_app_id = 12345
	check(Net.steam.get_friend_games().is_empty(), "friends in other games are not listed")


func test_join_friend_lobby_connects_to_its_owner() -> void:
	_use_fake()
	coop.request_join_steam(FakeSteam.FRIEND_LOBBY)
	await wait_frames(3)
	check(fake.calls.has("joinLobby %d" % FakeSteam.FRIEND_LOBBY), "joined the lobby")
	check(FakeSteamPeer.log_lines.has("client %d" % FakeSteam.FRIEND_ID), "connects to the lobby owner (%s)" % ", ".join(FakeSteamPeer.log_lines))
	check_eq(Net.get_backend_name(), "steam", "Steam backend")
	check(coop.status.begins_with("Joining"), "status says joining (%s)" % coop.status)


func test_lobby_from_another_game_is_refused() -> void:
	fake.lobby_owner[6006] = FakeSteam.FRIEND_ID
	fake.lobby_data[6006] = {"game": "spacewar"}
	_use_fake()
	coop.request_join_steam(6006)
	await wait_frames(3)
	check(not Net.is_online(), "did not connect")
	check(fake.calls.has("leaveLobby 6006"), "left that lobby")
	check(coop.status.contains("not from this game"), "says why (%s)" % coop.status)
