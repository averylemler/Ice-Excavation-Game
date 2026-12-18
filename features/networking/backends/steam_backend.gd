class_name SteamBackend
extends NetBackend
## Internet play through Steam (GodotSteam's SteamMultiplayerPeer). Steam
## relays the connection, so nobody opens router ports. The "address" to join
## is the host's Steam ID (from the lobby owner). Lobbies are handled by
## SteamLobby (features/networking/steam/), not here.

var _make_peer: Callable


## make_peer returns a new SteamMultiplayerPeer (or a test double).
func _init(make_peer: Callable) -> void:
	_make_peer = make_peer


## Overrides NetBackend.get_backend_name().
func get_backend_name() -> String:
	return "steam"


## Overrides NetBackend.create_host_peer().
func create_host_peer() -> MultiplayerPeer:
	var peer: MultiplayerPeer = _make_peer.call() as MultiplayerPeer
	if peer == null:
		Log.error(&"net", "Steam host failed: the GodotSteam plugin is not installed")
		return null
	var err: int = SteamLobby.as_int(peer.call("create_host", 0))
	if err != OK:
		Log.error(&"net", "Steam host failed: %s" % error_string(err))
		return null
	return peer


## Overrides NetBackend.create_client_peer().
func create_client_peer(address: String) -> MultiplayerPeer:
	var peer: MultiplayerPeer = _make_peer.call() as MultiplayerPeer
	if peer == null or not address.is_valid_int():
		Log.error(&"net", "Steam join failed: no plugin or bad Steam ID '%s'" % address)
		return null
	var err: int = SteamLobby.as_int(peer.call("create_client", address.to_int(), 0))
	if err != OK:
		Log.error(&"net", "Steam join %s failed: %s" % [address, error_string(err)])
		return null
	return peer
