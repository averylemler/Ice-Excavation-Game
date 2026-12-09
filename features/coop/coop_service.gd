class_name CoopService
extends Node
## Co-op sessions for the dig site: hosting, joining, leaving, and sending the
## whole dig to a player who joins (late-join sync). Lives in the level, next
## to the other services, so RPC paths match on every PC.
## Uses Net for connections and SaveService's sections for the dig data.
## Must NOT change game state itself: a joining PC only loads what the host sent.

## Emitted on every PC when the co-op state changes (UI refreshes).
signal state_changed()

## Upgrade folders that go into content_fingerprint().
const FINGERPRINT_DIRS: PackedStringArray = ["res://data/upgrades", "res://data/upgrades/pit", "res://data/upgrades/caves"]
const PIT_CONFIG: PitConfig = preload("res://data/pit/pit_config.tres")

## The Players node; a joining PC clears its own offline player from it.
@export var players_root: Node

## Short status text for the UI ("Hosting", "Joining 192.168.1.5...", ...).
var status: String = "Playing alone"
## Size of the last dig sync, for the debug overlay.
var last_sync_bytes: int = 0
var last_sync_ms: float = 0.0

## Status kept across the level reload that follows leaving a game as a
## client, so the reason ("could not reach the host") is still shown after.
static var _carried_status: String = ""
static var _fingerprint: String = ""

var _sync_started_msec: int = 0
var _was_client: bool = false


func _ready() -> void:
	Net.peer_joined.connect(_on_peer_joined)
	Net.peer_left.connect(func(_id: int) -> void: state_changed.emit())
	Net.joined_host.connect(_on_joined_host)
	Net.join_failed.connect(func() -> void: _set_status("Could not reach the host"))
	Net.session_ended.connect(_on_session_ended)
	Net.steam.lobby_hosted.connect(_on_steam_lobby_hosted)
	Net.steam.lobby_entered.connect(_on_steam_lobby_entered)
	Net.steam.lobby_failed.connect(_set_status)
	Net.steam.invite_accepted.connect(request_join_steam)
	Net.steam.state_changed.connect(func() -> void: state_changed.emit())
	if Net.is_client():
		status = "Joined a co-op game"
	elif _carried_status != "":
		status = _carried_status
		_carried_status = ""
		_announce.call_deferred(status)
	var invite: int = Net.steam.take_pending_invite()
	if invite != 0:
		request_join_steam.call_deferred(invite)
	var launch: String = PitLaunch.take_coop_request()
	if launch != "":
		_start_from_title.call_deferred(launch)


## A short code for this copy of the game: the ids of every tool and upgrade,
## the save schema and the pit layers. Two PCs with different versions of the
## game almost always get different codes, so the host can refuse a friend
## whose game would not match (co-op needs the same version on both PCs).
static func content_fingerprint() -> String:
	if _fingerprint != "":
		return _fingerprint
	var parts: PackedStringArray = PackedStringArray([str(SaveMigrations.CURRENT_SCHEMA)])
	for tool: ToolDefinition in ToolCatalog.get_all():
		parts.append("%s:%d" % [tool.id, tool.tier])
	for dir: String in FINGERPRINT_DIRS:
		for res: Resource in ResourceCatalog.load_all(dir):
			var def: UpgradeDefinition = res as UpgradeDefinition
			if def != null:
				parts.append("%s:%d" % [def.id, def.cost])
	for layer: PitLayer in PIT_CONFIG.layers:
		parts.append("%.2f" % layer.thickness)
	parts.sort()
	_fingerprint = "%08x" % hash(",".join(parts))
	return _fingerprint


## Hosts a co-op game over Steam: makes a lobby, then hosts in it. Friends
## join through Steam's invite or the "Friends playing" list.
func request_host_steam() -> void:
	if Net.is_online() or not Net.steam.is_available():
		return
	_set_status("Making a Steam lobby...")
	Net.steam.request_create_lobby()


## Joins a friend's Steam lobby. Like request_join, this PC's own dig is put
## aside and the host's dig loads once connected.
func request_join_steam(lobby_id: int) -> void:
	if Net.is_online() or not Net.steam.is_available():
		Net.notify_peer(Net.local_peer_id(), "Leave this co-op game first")
		return
	_set_status("Joining a friend's lobby...")
	Net.steam.request_join_lobby(lobby_id)


## Opens Steam's invite window (while hosting on Steam).
func request_invite() -> void:
	Net.steam.open_invite_dialog()


## Starts hosting a co-op game on this PC over the local network (LAN).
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
	_begin_join(ENetBackend.new(), address.strip_edges(), address.strip_edges())


## Leaves the co-op game. Hosts keep playing alone; clients go back to their own dig.
func request_leave() -> void:
	if Net.is_online():
		Net.leave("left the game")


## Lines for the debug overlay's co-op panel.
func debug_lines() -> PackedStringArray:
	return PackedStringArray([
		status,
		"online %s  host %s  peers %s" % [Net.is_online(), Net.is_host(), str(Net.get_peers())],
		"backend %s" % Net.get_backend_name(),
		"last dig sync: %d bytes in %.0f ms" % [last_sync_bytes, last_sync_ms],
	])


## Client -> host: send me the whole dig. `fingerprint` is the client's
## content_fingerprint(); a different one means a different game version.
@rpc("any_peer", "call_remote", "reliable")
func _rpc_request_sync(fingerprint: String = "") -> void:
	if not Net.is_host():
		return
	var peer_id: int = multiplayer.get_remote_sender_id()
	if fingerprint != content_fingerprint():
		Log.warn(&"coop", "Peer %d has another game version (%s, host %s)" % [peer_id, fingerprint, content_fingerprint()])
		Net.notify_peer(Net.local_peer_id(), "A friend tried to join with a different version of the game.")
		_rpc_refuse.rpc_id(peer_id, content_fingerprint())
		return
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


## Host -> one client: your game is a different version; you can't join.
@rpc("authority", "call_remote", "reliable")
func _rpc_refuse(host_fingerprint: String) -> void:
	Log.warn(&"coop", "Host refused us: version %s, ours %s" % [host_fingerprint, content_fingerprint()])
	Net.leave("different game version")
	_set_status("The host has a different version of the game (code %s, yours %s). Download the same version on both computers." % [
			host_fingerprint, content_fingerprint()])


# Shows a status line on the HUD once the level is up.
func _announce(text: String) -> void:
	await get_tree().create_timer(1.0).timeout
	Net.notify_peer(Net.local_peer_id(), text)


# Title screen's Co-op choice, once the pit has been built or loaded.
func _start_from_title(request: String) -> void:
	var pit: PitService = GameSession.pit
	if pit != null and pit.seed == 0:
		await pit.pit_started
	await get_tree().process_frame
	if request == "host":
		request_host()
		Net.notify_peer(Net.local_peer_id(), status)
	else:
		request_join(request)


func _begin_join(backend: NetBackend, address: String, label: String) -> void:
	if Net.join(backend, address):
		_was_client = true
		_clear_local_players()
		_set_status("Joining %s..." % label)
	else:
		_set_status("Could not start joining %s" % label)


func _on_steam_lobby_hosted(_lobby_id: int) -> void:
	if Net.is_online():
		return
	if Net.start_host(Net.steam.make_backend()):
		_set_status("Hosting on Steam. Press Invite friends, or friends can join from their Steam friends list.")
	else:
		Net.steam.leave_lobby()
		_set_status("Could not host on Steam")


func _on_steam_lobby_entered(owner_steam_id: int) -> void:
	if Net.is_online():
		return
	_begin_join(Net.steam.make_backend(), str(owner_steam_id), "your friend's game")


func _on_joined_host() -> void:
	_sync_started_msec = Time.get_ticks_msec()
	_set_status("Connected. Loading the host's dig...")
	_rpc_request_sync.rpc_id(Net.HOST_PEER_ID, content_fingerprint())


func _on_peer_joined(_peer_id: int) -> void:
	if Net.is_host():
		Net.notify_peer(Net.local_peer_id(), "A friend joined!")
	state_changed.emit()


func _on_session_ended(reason: String) -> void:
	var was_client: bool = _was_client
	_was_client = false
	if reason == "could not reach the host":
		_set_status("Could not reach the host. Check the address, that your friend pressed Host, and their firewall.")
	elif reason != "different game version":
		_set_status("Playing alone" if reason == "left the game" else "Playing alone (%s)" % reason)
	if was_client:
		_carried_status = status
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
