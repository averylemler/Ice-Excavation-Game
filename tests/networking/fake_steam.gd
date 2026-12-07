class_name FakeSteam
extends RefCounted
## Stands in for the GodotSteam "Steam" singleton in tests: same method and
## signal names, answers at once, and records what the game asked for.

signal lobby_created(result: int, lobby_id: int)
signal lobby_joined(lobby_id: int, permissions: int, locked: bool, response: int)
signal lobby_chat_update(lobby_id: int, changed_id: int, making_change_id: int, chat_state: int)
signal join_requested(lobby_id: int, friend_id: int)

const MY_ID: int = 1001
const FRIEND_ID: int = 2002
const FRIEND_LOBBY: int = 5005

var init_status: int = 0
var calls: PackedStringArray = PackedStringArray()
## Lobby id -> data written with setLobbyData.
var lobby_data: Dictionary = {FRIEND_LOBBY: {"game": "permafrost_dig"}}
var lobby_owner: Dictionary = {FRIEND_LOBBY: FRIEND_ID}
var friend_app_id: int = 480


## Same as GodotSteam: {"status": 0 ok, "verbal": text}.
func steamInitEx(_app_id: int, _embed: bool) -> Dictionary:
	return {"status": init_status, "verbal": "fake"}


## Makes lobby 777 owned by us, answering on the next frame like Steam.
func createLobby(lobby_type: int, max_players: int) -> void:
	calls.append("createLobby %d %d" % [lobby_type, max_players])
	lobby_owner[777] = MY_ID
	lobby_created.emit.call_deferred(1, 777)


## Joins a lobby, answering on the next frame.
func joinLobby(id: int) -> void:
	calls.append("joinLobby %d" % id)
	lobby_joined.emit.call_deferred(id, 0, false, 1 if lobby_owner.has(id) else 2)


## Records leaving.
func leaveLobby(id: int) -> void:
	calls.append("leaveLobby %d" % id)


## Stores lobby data.
func setLobbyData(id: int, key: String, value: String) -> bool:
	if not lobby_data.has(id):
		lobby_data[id] = {}
	(lobby_data[id] as Dictionary)[key] = value
	return true


## Reads lobby data.
func getLobbyData(id: int, key: String) -> String:
	return str((lobby_data.get(id, {}) as Dictionary).get(key, ""))


## The lobby's owner.
func getLobbyOwner(id: int) -> int:
	return SteamLobby.as_int(lobby_owner.get(id, 0))


## Our Steam ID.
func getSteamID() -> int:
	return MY_ID


## Our Steam name.
func getPersonaName() -> String:
	return "Tester"


## A Steam user's name.
func getFriendPersonaName(id: int) -> String:
	return "Tester" if id == MY_ID else "Friend %d" % id


## Two members in any lobby: us and the friend.
func getNumLobbyMembers(_id: int) -> int:
	return 2


## Member by index.
func getLobbyMemberByIndex(_id: int, index: int) -> int:
	return MY_ID if index == 0 else FRIEND_ID


## One friend.
func getFriendCount(_flags: int) -> int:
	return 1


## The friend.
func getFriendByIndex(_index: int, _flags: int) -> int:
	return FRIEND_ID


## The friend plays our app in FRIEND_LOBBY.
func getFriendGamePlayed(_id: int) -> Dictionary:
	return {"id": friend_app_id, "lobby": FRIEND_LOBBY}


## Records the invite window.
func activateGameOverlayInviteDialog(id: int) -> void:
	calls.append("invite %d" % id)
