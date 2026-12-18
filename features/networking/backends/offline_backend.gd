class_name OfflineBackend
extends NetBackend
## Single-player backend: "host with zero friends". Uses Godot's
## OfflineMultiplayerPeer so every request_/_apply_ path runs exactly as it
## will online, with this PC as peer 1 (the host).


## Overrides NetBackend.get_backend_name().
func get_backend_name() -> String:
	return "offline"


## Overrides NetBackend.create_host_peer().
func create_host_peer() -> MultiplayerPeer:
	return OfflineMultiplayerPeer.new()


## Overrides NetBackend.create_client_peer().
func create_client_peer(_address: String) -> MultiplayerPeer:
	Log.error(&"net", "Offline backend cannot join a session")
	return null
