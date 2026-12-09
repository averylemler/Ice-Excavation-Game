extends Node
## Autoload "Net": starts and ends sessions, tracks connected peers and
## answers "am I the host?". Hides which backend (offline / ENet / Steam) is used.
## Must NOT hold game state (money, ice, ...). Services own that.

signal session_started()
signal session_ended(reason: String)
signal peer_joined(peer_id: int)
signal peer_left(peer_id: int)
## Client only: the connection to the host is up (we have a peer id now).
signal joined_host()
## Client only: could not reach the host.
signal join_failed()
## A short message for this player (e.g. "Pack full!"). The HUD shows it.
signal notification_received(text: String)

const HOST_PEER_ID: int = 1

## Steam lobbies (host / invite / join friends). Always present; check
## steam.is_available() because Steam or the plugin may be missing.
var steam: SteamLobby = null

var _backend: NetBackend = null
var _peers: Array[int] = []


func _ready() -> void:
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.server_disconnected.connect(_on_server_disconnected)
	multiplayer.connected_to_server.connect(_on_connected_to_server)
	multiplayer.connection_failed.connect(_on_connection_failed)
	steam = SteamLobby.new()
	steam.name = "SteamLobby"
	steam.config = load("res://data/steam_config.tres") as SteamConfig
	add_child(steam)
	# Single-player by default: we are the host from the first frame.
	start_host(OfflineBackend.new())


## Starts a session where this PC is the host.
func start_host(backend: NetBackend) -> bool:
	var peer: MultiplayerPeer = backend.create_host_peer()
	if peer == null:
		return false
	_backend = backend
	multiplayer.multiplayer_peer = peer
	_peers = [HOST_PEER_ID]
	Log.info(&"net", "Hosting with backend '%s'" % backend.get_backend_name())
	session_started.emit()
	return true


## Joins a host. Game services must be reset by the level when this succeeds.
func join(backend: NetBackend, address: String) -> bool:
	var peer: MultiplayerPeer = backend.create_client_peer(address)
	if peer == null:
		return false
	_backend = backend
	multiplayer.multiplayer_peer = peer
	_peers = []
	Log.info(&"net", "Joining %s with backend '%s'" % [address, backend.get_backend_name()])
	return true


## Leaves the session and returns to offline single-player.
func leave(reason: String = "left") -> void:
	Log.info(&"net", "Session ended: %s" % reason)
	if multiplayer.multiplayer_peer != null:
		multiplayer.multiplayer_peer.close()
	steam.leave_lobby()
	start_host(OfflineBackend.new())
	session_ended.emit(reason)


## True while connected to other PCs (hosting with ENet/Steam, or joined).
func is_online() -> bool:
	return _backend != null and not _backend is OfflineBackend


## True on a client that is connected to a host (not the host itself).
func is_client() -> bool:
	return is_online() and not is_host()


## This PC's LAN addresses (IPv4) to tell a friend who wants to join.
func get_lan_addresses() -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	for address: String in IP.get_local_addresses():
		if address.count(".") == 3 and not address.begins_with("127.") and not address.begins_with("169.254."):
			out.append(address)
	return out


## True on the PC that owns the real game state (peer 1). True in single-player.
func is_host() -> bool:
	return _is_active() and multiplayer.is_server()


## This PC's peer id (1 for the host, 0 while a join is still connecting).
func local_peer_id() -> int:
	return multiplayer.get_unique_id() if _is_active() else 0


## All peer ids in the session, including the host.
func get_peers() -> Array[int]:
	return _peers.duplicate()


## Shows a short message to one player. Host-side services use this to
## explain why a request was refused. Safe to call with our own id.
func notify_peer(peer_id: int, text: String) -> void:
	if peer_id == local_peer_id():
		notification_received.emit(text)
	else:
		_rpc_notify.rpc_id(peer_id, text)


## Name of the active backend, for the debug overlay.
func get_backend_name() -> String:
	return _backend.get_backend_name() if _backend != null else "none"


## Lines for the debug overlay's networking panel.
func debug_lines() -> PackedStringArray:
	return PackedStringArray([
		"backend: %s" % get_backend_name(),
		"is_host: %s   my id: %d" % [is_host(), local_peer_id()],
		"peers: %s" % str(_peers),
	])


## Host -> one client: show a message.
@rpc("authority", "call_remote", "reliable")
func _rpc_notify(text: String) -> void:
	notification_received.emit(text)


# True while the multiplayer peer is connected (asking a connecting or closed
# peer for its id logs an error).
func _is_active() -> bool:
	var peer: MultiplayerPeer = multiplayer.multiplayer_peer
	return peer != null and peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED


func _on_peer_connected(peer_id: int) -> void:
	ENetBackend.extend_timeout(multiplayer.multiplayer_peer, peer_id)
	if not _peers.has(peer_id):
		_peers.append(peer_id)
	Log.info(&"net", "Peer joined: %d" % peer_id)
	peer_joined.emit(peer_id)


func _on_peer_disconnected(peer_id: int) -> void:
	_peers.erase(peer_id)
	Log.info(&"net", "Peer left: %d" % peer_id)
	peer_left.emit(peer_id)


func _on_server_disconnected() -> void:
	leave("host disconnected")


func _on_connected_to_server() -> void:
	_peers = [HOST_PEER_ID, local_peer_id()]
	Log.info(&"net", "Connected to host as peer %d" % local_peer_id())
	session_started.emit()
	joined_host.emit()


func _on_connection_failed() -> void:
	Log.warn(&"net", "Could not reach the host")
	join_failed.emit()
	leave("could not reach the host")
