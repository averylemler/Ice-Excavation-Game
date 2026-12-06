extends Node
## Autoload "Net": starts and ends sessions, tracks connected peers and
## answers "am I the host?". Hides which backend (offline / ENet / Steam) is used.
## Must NOT hold game state (money, ice, ...). Services own that.

signal session_started()
signal session_ended(reason: String)
signal peer_joined(peer_id: int)
signal peer_left(peer_id: int)
## A short message for this player (e.g. "Pack full!"). The HUD shows it.
signal notification_received(text: String)

const HOST_PEER_ID: int = 1

var _backend: NetBackend = null
var _peers: Array[int] = []


func _ready() -> void:
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.server_disconnected.connect(_on_server_disconnected)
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
	session_ended.emit(reason)
	start_host(OfflineBackend.new())


## True on the PC that owns the real game state (peer 1). True in single-player.
func is_host() -> bool:
	return multiplayer.multiplayer_peer != null and multiplayer.is_server()


## This PC's peer id (1 for the host).
func local_peer_id() -> int:
	return multiplayer.get_unique_id()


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


func _on_peer_connected(peer_id: int) -> void:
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
