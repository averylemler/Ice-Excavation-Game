class_name ENetBackend
extends NetBackend
## LAN / localhost backend for development testing (two windows on one PC).
## Players will use the Steam backend (Milestone 2) instead.

const DEFAULT_PORT: int = 24580
const MAX_CLIENTS: int = 3  # host + 3 friends = 4 players


func get_backend_name() -> String:
	return "enet"


func create_host_peer() -> MultiplayerPeer:
	var peer: ENetMultiplayerPeer = ENetMultiplayerPeer.new()
	var err: Error = peer.create_server(DEFAULT_PORT, MAX_CLIENTS)
	if err != OK:
		Log.error(&"net", "ENet host failed on port %d: %s" % [DEFAULT_PORT, error_string(err)])
		return null
	return peer


func create_client_peer(address: String) -> MultiplayerPeer:
	var peer: ENetMultiplayerPeer = ENetMultiplayerPeer.new()
	var err: Error = peer.create_client(address, DEFAULT_PORT)
	if err != OK:
		Log.error(&"net", "ENet join %s failed: %s" % [address, error_string(err)])
		return null
	return peer
