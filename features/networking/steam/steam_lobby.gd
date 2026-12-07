class_name SteamLobby
extends Node
## Steam lobbies: start Steam, make a lobby to host in, join a friend's lobby,
## open Steam's invite window, list friends who are playing. Created by Net as
## its child. Talks to the GodotSteam plugin by name, so the game still runs
## (Steam just shows as unavailable) when the plugin or Steam is missing.
## Must NOT start or join sessions itself: it emits lobby_hosted /
## lobby_entered and CoopService calls Net.start_host / Net.join.

## Steam state changed (lobby, members, friends list). UI refreshes.
signal state_changed()
## Our new lobby is ready: start hosting.
signal lobby_hosted(lobby_id: int)
## We are in a friend's lobby: connect to its owner (the host).
signal lobby_entered(owner_steam_id: int)
## Making or joining a lobby failed.
signal lobby_failed(reason: String)
## The player accepted a Steam invite (or "Join game" in the friends list).
signal invite_accepted(lobby_id: int)

## Steamworks values used here (from the Steamworks SDK enums).
const RESULT_OK: int = 1
const ENTER_RESPONSE_SUCCESS: int = 1
const FRIEND_FLAG_IMMEDIATE: int = 4
const TAG_KEY: String = "game"

## Settings (App ID, lobby size). Net sets it before adding this node.
var config: SteamConfig = null
## Why Steam can't be used, empty when it can.
var unavailable_reason: String = "not started"
## The lobby we are in, 0 when none.
var lobby_id: int = 0

var _steam: Object = null
var _make_peer: Callable = Callable()
var _pending_invite: int = 0
var _creating: bool = false


func _ready() -> void:
	if _steam == null:
		_start_real_steam()


## Uses this Steam object and peer maker instead of the plugin (tests). Pass
## null to go back to "Steam unavailable".
func use_api(steam: Object, make_peer: Callable) -> void:
	_disconnect_signals()
	_steam = steam
	_make_peer = make_peer
	lobby_id = 0
	_creating = false
	if _steam == null:
		unavailable_reason = "not started"
	else:
		_init_steam()
	state_changed.emit()


## True when Steam is running and logged in, so lobbies can be used.
func is_available() -> bool:
	return _steam != null and unavailable_reason == ""


## A value from the plugin (Variant) as an int; 0 when it isn't a number.
static func as_int(value: Variant) -> int:
	if value is int or value is float or value is bool:
		var out: int = value
		return out
	return 0


## A backend that connects through Steam, for Net.start_host / Net.join.
func make_backend() -> SteamBackend:
	return SteamBackend.new(_make_peer)


## Makes a lobby for this PC to host in. lobby_hosted follows.
func request_create_lobby() -> void:
	if not is_available() or lobby_id != 0 or _creating:
		return
	_creating = true
	_steam.call("createLobby", config.lobby_type, config.max_players)
	state_changed.emit()


## Joins a friend's lobby. lobby_entered follows.
func request_join_lobby(id: int) -> void:
	if not is_available() or lobby_id != 0 or id == 0:
		return
	_steam.call("joinLobby", id)


## Leaves the current lobby (Net.leave calls this).
func leave_lobby() -> void:
	if _steam != null and lobby_id != 0:
		_steam.call("leaveLobby", lobby_id)
	lobby_id = 0
	_creating = false
	state_changed.emit()


## Opens Steam's overlay window to invite friends into our lobby.
func open_invite_dialog() -> void:
	if is_available() and lobby_id != 0:
		_steam.call("activateGameOverlayInviteDialog", lobby_id)


## A lobby from an invite that started the game (+connect_lobby), once.
func take_pending_invite() -> int:
	var id: int = _pending_invite
	_pending_invite = 0
	return id


## This player's Steam name.
func get_my_name() -> String:
	return str(_steam.call("getPersonaName")) if is_available() else ""


## Steam names of everyone in our lobby.
func get_member_names() -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	if not is_available() or lobby_id == 0:
		return out
	var count: int = as_int(_steam.call("getNumLobbyMembers", lobby_id))
	for i: int in count:
		var member: int = as_int(_steam.call("getLobbyMemberByIndex", lobby_id, i))
		out.append(str(_steam.call("getFriendPersonaName", member)))
	return out


## Friends playing this game in a lobby: [{"name": String, "lobby_id": int}].
func get_friend_games() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not is_available():
		return out
	var count: int = as_int(_steam.call("getFriendCount", FRIEND_FLAG_IMMEDIATE))
	for i: int in count:
		var friend: int = as_int(_steam.call("getFriendByIndex", i, FRIEND_FLAG_IMMEDIATE))
		var game: Dictionary = _steam.call("getFriendGamePlayed", friend) as Dictionary
		var lobby: int = as_int(game.get("lobby", 0))
		if as_int(game.get("id", 0)) == config.app_id and lobby != 0:
			out.append({"name": str(_steam.call("getFriendPersonaName", friend)), "lobby_id": lobby})
	return out


## Lines for the debug overlay's Steam panel.
func debug_lines() -> PackedStringArray:
	var lines: PackedStringArray = PackedStringArray([
		"steam: %s  app %d" % ["ready" if is_available() else unavailable_reason, config.app_id],
	])
	if is_available():
		lines.append("me: %s  lobby: %d" % [get_my_name(), lobby_id])
		lines.append("members: %s" % ", ".join(get_member_names()))
	return lines


func _start_real_steam() -> void:
	if not Engine.has_singleton("Steam"):
		unavailable_reason = "GodotSteam plugin not installed"
		return
	_steam = Engine.get_singleton("Steam")
	_make_peer = func() -> MultiplayerPeer:
		return ClassDB.instantiate("SteamMultiplayerPeer") as MultiplayerPeer
	_init_steam()
	_check_command_line()


func _init_steam() -> void:
	var result: Dictionary = _steam.call("steamInitEx", config.app_id, true) as Dictionary
	var status: int = as_int(result.get("status", 1))
	if status != 0:
		unavailable_reason = "Steam not running (%s)" % str(result.get("verbal", status))
		Log.warn(&"steam", unavailable_reason)
		return
	unavailable_reason = ""
	_steam.connect("lobby_created", _on_lobby_created)
	_steam.connect("lobby_joined", _on_lobby_joined)
	_steam.connect("lobby_chat_update", _on_lobby_chat_update)
	_steam.connect("join_requested", _on_join_requested)
	Log.info(&"steam", "Steam ready as %s (app %d)" % [get_my_name(), config.app_id])


func _disconnect_signals() -> void:
	if _steam == null:
		return
	for pair: Array in [["lobby_created", _on_lobby_created], ["lobby_joined", _on_lobby_joined],
			["lobby_chat_update", _on_lobby_chat_update], ["join_requested", _on_join_requested]]:
		var sig: String = pair[0]
		var target: Callable = pair[1]
		if _steam.is_connected(sig, target):
			_steam.disconnect(sig, target)


## Steam starts the game with "+connect_lobby <id>" when an invite is accepted
## while the game is closed.
func _check_command_line() -> void:
	var args: PackedStringArray = OS.get_cmdline_args()
	var at: int = args.find("+connect_lobby")
	if at >= 0 and at + 1 < args.size() and args[at + 1].is_valid_int():
		_pending_invite = args[at + 1].to_int()


func _on_lobby_created(result: int, id: int) -> void:
	_creating = false
	if result != RESULT_OK:
		lobby_failed.emit("Steam could not make a lobby (code %d)" % result)
		state_changed.emit()
		return
	lobby_id = id
	_steam.call("setLobbyData", id, TAG_KEY, config.game_tag)
	_steam.call("setLobbyData", id, "name", "%s's dig" % get_my_name())
	Log.info(&"steam", "Lobby %d made" % id)
	lobby_hosted.emit(id)
	state_changed.emit()


func _on_lobby_joined(id: int, _permissions: int, _locked: Variant, response: int) -> void:
	if response != ENTER_RESPONSE_SUCCESS:
		lobby_failed.emit("Could not join the lobby (Steam code %d)" % response)
		return
	lobby_id = id
	var owner: int = as_int(_steam.call("getLobbyOwner", id))
	state_changed.emit()
	if owner == as_int(_steam.call("getSteamID")):
		return  # our own lobby: Steam reports the host joining it too
	if str(_steam.call("getLobbyData", id, TAG_KEY)) != config.game_tag:
		leave_lobby()
		lobby_failed.emit("That lobby is not from this game")
		return
	Log.info(&"steam", "In lobby %d, host is %d" % [id, owner])
	lobby_entered.emit(owner)


func _on_lobby_chat_update(_id: int, _changed: int, _making_change: int, _state: int) -> void:
	state_changed.emit()


func _on_join_requested(id: int, _friend: int) -> void:
	invite_accepted.emit(id)
