# Networking

Who is host, who is connected. Section 1 and 6.8. Autoload `Net`.

| File | Job |
|---|---|
| `net.gd` | Start/join/leave, `is_host()`, `is_online()`, `is_client()`, peer list, LAN addresses, `notify_peer()` messages |
| `backends/offline_backend.gd` | Single-player (default) |
| `backends/enet_backend.gd` | LAN testing (two windows on one PC) |
| `backends/net_backend.gd` | Base class; Steam backend comes in Milestone 2 |

The game-side co-op flow (host/join buttons, sending the dig to a joining player) is in `features/coop/`.
