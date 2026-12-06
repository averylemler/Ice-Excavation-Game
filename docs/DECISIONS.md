# Decisions log

One entry per technical or design decision: what, why, alternatives considered. Newest first.

## 2026-12-06: Player-hosted co-op via Steam lobbies
- **Decision:** one player hosts; friends join through Steam (GodotSteam + SteamMultiplayerPeer). Offline peer for single-player, ENet for local testing.
- **Why:** free, standard for 4-player co-op, no router setup for players.
- **Rejected:** dedicated servers (ongoing cost, not needed for co-op).

## 2026-12-06: GDScript, standard Godot 4.7.2 build
- **Why:** Godot's built-in language, nothing extra to install, fastest iteration. Performance-critical pieces (ice meshing) may move to C++ GDExtension later behind the same interface.

## Pending: ice deformation backend
- Custom SDF + marching cubes vs Voxel Tools plugin. Decided by the Milestone 1 spike (task 4).
