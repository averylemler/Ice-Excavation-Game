class_name FakeSteamPeer
extends OfflineMultiplayerPeer
## Stands in for SteamMultiplayerPeer in tests: records create_host /
## create_client. Works like single-player otherwise.

## What the game asked for, e.g. "client 2002".
static var log_lines: PackedStringArray = PackedStringArray()


## Same name as SteamMultiplayerPeer.create_host.
func create_host(virtual_port: int) -> int:
	log_lines.append("host %d" % virtual_port)
	return OK


## Same name as SteamMultiplayerPeer.create_client.
func create_client(steam_id: int, _virtual_port: int) -> int:
	log_lines.append("client %d" % steam_id)
	return OK
