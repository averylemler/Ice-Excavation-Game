class_name NetBackend
extends RefCounted
## Base class for a way of connecting players (offline, ENet, Steam).
## A backend only creates the MultiplayerPeer. It must NOT touch game state;
## Net (net.gd) owns the session and the peer list.

## Short name shown on the debug overlay, e.g. "offline".
func get_backend_name() -> String:
	return "base"


## Creates the peer for hosting. Returns null and logs on failure.
func create_host_peer() -> MultiplayerPeer:
	return null


## Creates the peer for joining a host. Returns null and logs on failure.
func create_client_peer(_address: String) -> MultiplayerPeer:
	return null
