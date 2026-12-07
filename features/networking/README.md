# Networking

Who is host, who is connected. Section 1 and 6.8. Autoload `Net`.

| File | Job |
|---|---|
| `net.gd` | Start/join/leave, `is_host()`, `is_online()`, `is_client()`, peer list, LAN addresses, `notify_peer()` messages |
| `backends/offline_backend.gd` | Single-player (default) |
| `backends/enet_backend.gd` | LAN testing (two windows on one PC) |
| `backends/steam_backend.gd` | Internet play through Steam (GodotSteam `SteamMultiplayerPeer`) |
| `backends/net_backend.gd` | Base class |
| `steam/steam_lobby.gd` | `Net.steam`: start Steam, make/join lobbies, invite window, friends playing. Works (as "unavailable") without the plugin |
| `steam/steam_config.gd` | Settings resource; values in `data/steam_config.tres` (App ID 480 for testing) |

**Plugin:** GodotSteam GDExtension 4.24 (AssetLib: "GodotSteam GDExtension"), installs into `addons/godotsteam/`. Without it, everything but Steam works.

**Debug:** F3 "Network" and "Steam" panels. Tests use `tests/networking/fake_steam.gd`.

The game-side co-op flow (host/join buttons, sending the dig to a joining player) is in `features/coop/`.
