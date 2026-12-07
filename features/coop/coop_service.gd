class_name CoopService
extends Node
## Co-op sessions for the dig site: hosting, joining, leaving, and sending the
## whole dig to a player who joins (late-join sync). Lives in the level, next
## to the other services, so RPC paths match on every PC.
## Uses Net for connections and SaveService's sections for the dig data.
## Must NOT change game state itself: a joining PC only loads what the host sent.

## Emitted on every PC when the co-op state changes (UI refreshes).
signal state_changed()

## The Players node; a joining PC clears its own offline player from it.
@export var players_root: Node

## Short status text for the UI ("Hosting", "Joining 192.168.1.5...", ...).
var status: String = "Playing alone"
## Size of the last dig sync, for the debug overlay.
var last_sync_bytes: int = 0
var last_sync_ms: float = 0.0

var _sync_started_msec: int = 0
var _was_client: bool = false


func _ready() -> void:
	Net.peer_joined.connect(_on_peer_joined)
	Net.peer_left.connect(func(_id: int) -> void: state_changed.emit())
	Net.joined_host.connect(_on_joined_host)
	Net.join_failed.connect(func() -> void: _set_status("Could not reach the host"))
	Net.session_ended.connect(_on_session_ended)
	if Net.is_client():
		status = "Joined a co-op game"


## Starts hosting a co-op game on this PC (LAN for now, Steam later).
func request_host() -> void:
	if Net.is_online():
		return
	if Net.start_host(ENetBackend.new()):
		_set_status("Hosting. Friends join: %s" % ", ".join(Net.get_lan_addresses()))
	else:
		_set_status("Could not host (port %d busy?)" % ENetBackend.DEFAULT_PORT)


## Joins a co-op game at this address. This PC's own dig is put aside (its save
## is not touched) and replaced by the host's dig once connected.
func request_join(address: String) -> void:
	if Net.is_online() or address.strip_edges() == "":
		return
	if Net.join(ENetBackend.new(), address.strip_edges()):
		_was_client = true
		_clear_local_players()
		_set_status("Joining %s..." % address.strip_edges())
	else:
		_set_status("Could not start joining %s" % address)


## Leaves the co-op game. Hosts keep playing alone; clients go back to their own dig.
func request_leave() -> void:
	if Net.is_online():
		Net.leave("left the game")


## Lines for the debug overlay's co-op panel.
func debug_lines() -> PackedStringArray:
	return PackedStringArray([
		status,
		"online %s  host %s  peers %s" % [Net.is_online(), Net.is_host(), str(Net.get_peers())],
		"last dig sync: %d bytes in %.0f ms" % [last_sync_bytes, last_sync_ms],
	])


## Client -> host: send me the whole dig.
@rpc("any_peer", "call_remote", "reliable")
func _rpc_request_sync() -> void:
	if not Net.is_host():
		return
	var peer_id: int = multiplayer.get_remote_sender_id()
	var sections: Dictionary = SaveService.build_save_data()["sections"]
	last_sync_bytes = var_to_bytes(sections).size()
	Log.info(&"coop", "Sending dig to peer %d (%d bytes)" % [peer_id, last_sync_bytes])
	_rpc_receive_sync.rpc_id(peer_id, sections)


## Host -> one client: the whole dig, same format as a save file's sections.
@rpc("authority", "call_remote", "reliable")
func _rpc_receive_sync(sections: Dictionary) -> void:
	last_sync_bytes = var_to_bytes(sections).size()
	last_sync_ms = Time.get_ticks_msec() - _sync_started_msec
	if not SaveService.apply_sections(sections):
		Log.error(&"coop", "Host's dig did not load; leaving")
		Net.leave("could not load the host's dig")
		return
	Log.info(&"coop", "Loaded host's dig (%d bytes, %.0f ms)" % [last_sync_bytes, last_sync_ms])
	_set_status("Joined a co-op game")


func _on_joined_host() -> void:
	_sync_started_msec = Time.get_ticks_msec()
	_set_status("Connected. Loading the host's dig...")
	_rpc_request_sync.rpc_id(Net.HOST_PEER_ID)


func _on_peer_joined(_peer_id: int) -> void:
	if Net.is_host():
		Net.notify_peer(Net.local_peer_id(), "A friend joined!")
	state_changed.emit()


func _on_session_ended(reason: String) -> void:
	var was_client: bool = _was_client
	_was_client = false
	_set_status("Playing alone")
	if was_client:
		# Back to our own dig: reload the level, which loads our own save.
		Log.info(&"coop", "Back to single-player (%s)" % reason)
		get_tree().call_deferred("reload_current_scene")
	else:
		for child: Node in players_root.get_children():
			if child.name != str(Net.local_peer_id()):
				child.queue_free()  # friends' players stay behind otherwise


func _clear_local_players() -> void:
	for child: Node in players_root.get_children():
		players_root.remove_child(child)  # the host's player 1 arrives with the same name
		child.queue_free()


func _set_status(text: String) -> void:
	status = text
	state_changed.emit()
