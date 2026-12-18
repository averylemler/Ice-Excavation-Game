class_name ENetBackend
extends NetBackend
## LAN / localhost backend for development testing (two windows on one PC).
## Players will use the Steam backend (Milestone 2) instead.

const DEFAULT_PORT: int = 24580
const MAX_CLIENTS: int = 3  # host + 3 friends = 4 players
## How long (ms) a silent connection is kept before it counts as dropped.
## Building or loading a pit stalls the game for several seconds (more on a
## slow PC), and ENet's default (as low as 5 s) dropped a friend who was
## still loading the host's dig (BUGS B-019). Not a gameplay number.
const TIMEOUT_MIN_MS: int = 30000
const TIMEOUT_MAX_MS: int = 90000
const TIMEOUT_LIMIT: int = 64


## Gives the connection to `peer_id` the long timeout above. Net calls this
## for every peer that connects (on the host and on the client).
static func extend_timeout(multiplayer_peer: MultiplayerPeer, peer_id: int) -> void:
	var enet: ENetMultiplayerPeer = multiplayer_peer as ENetMultiplayerPeer
	if enet == null:
		return
	var packet_peer: ENetPacketPeer = enet.get_peer(peer_id)
	if packet_peer != null:
		packet_peer.set_timeout(TIMEOUT_LIMIT, TIMEOUT_MIN_MS, TIMEOUT_MAX_MS)


## Overrides NetBackend.get_backend_name().
func get_backend_name() -> String:
	return "enet"


## Overrides NetBackend.create_host_peer().
func create_host_peer() -> MultiplayerPeer:
	var peer: ENetMultiplayerPeer = ENetMultiplayerPeer.new()
	var err: Error = peer.create_server(DEFAULT_PORT, MAX_CLIENTS)
	if err != OK:
		Log.error(&"net", "ENet host failed on port %d: %s" % [DEFAULT_PORT, error_string(err)])
		return null
	return peer


## Overrides NetBackend.create_client_peer().
func create_client_peer(address: String) -> MultiplayerPeer:
	var peer: ENetMultiplayerPeer = ENetMultiplayerPeer.new()
	var err: Error = peer.create_client(address, DEFAULT_PORT)
	if err != OK:
		Log.error(&"net", "ENet join %s failed: %s" % [address, error_string(err)])
		return null
	return peer
