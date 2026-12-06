# Networking

Who is host, who is connected. Section 1 and 6.8. Autoload `Net`.

| File | Job |
|---|---|
| `net.gd` | Start/join/leave, `is_host()`, peer list, `notify_peer()` messages |
| `backends/offline_backend.gd` | Single-player (default) |
| `backends/enet_backend.gd` | LAN testing (two windows on one PC) |
| `backends/net_backend.gd` | Base class; Steam backend comes in Milestone 2 |
