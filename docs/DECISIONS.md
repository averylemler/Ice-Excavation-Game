# Decisions log

One entry per technical or design decision: what, why, alternatives considered. Newest first.

## 2026-12-06: Own small test runner instead of GUT / gdUnit4
- **Decision:** `tests/run_tests.gd` + `tests/test_case.gd` (about 100 lines total).
- **Why:** no plugin to keep in step with Godot updates; one command, exit code for CI.
- **Revisit if:** we need mocking, parameterised tests or editor integration. GUT is the likely switch.

## 2026-12-06: Cross-service host calls are named `host_*`
- **Decision:** when one service's `_apply_*` must change another service's state, it calls a `host_*` method (asserts host, broadcasts its own result). See ARCHITECTURE section 3.
- **Why:** keeps "one place changes each value" without letting clients call those methods.

## 2026-12-06: Ice backend: custom SDF grid + surface nets in GDScript, meshing on worker threads
- **Decision:** our own code (`features/ice/`), not the Voxel Tools plugin.
- **Measured** (`tools/bench_ice.gd`, 1.5 m block, 4 cm cells, 8-cell chunks, cloud dev machine, 4 cores):
  - Carve data update (main thread): 0.6 ms (starter pick) to 1.2 ms (Sharpened Pick), 3 ms for a 20 cm brush.
  - Re-mesh of touched chunks: 6 ms (8.6 chunks) for the starter pick, 11 ms (15 chunks) with the upgrade, 17 ms for a 20 cm brush. This runs on worker threads, so the frame itself only pays for the carve plus swapping finished meshes in.
  - Full block mesh at load: about 140 ms.
- **Why:** meets the "< 8 ms per hit on the main thread" target today, zero dependencies, deterministic (same CarveOp = same ice on every PC, unit-tested), and every line is ours to debug.
- **Rejected for now:** Voxel Tools (Zylann). Powerful, but it is a large native dependency that must be rebuilt or re-downloaded for every Godot update (we plan to follow updates), and Milestone 1 only needs one small block. This was a desk comparison, not a hands-on benchmark of Voxel Tools.
- **Escape hatch:** if bigger tools or the 6 m mammoth block get too slow, move `IceMesher.build_chunk` to C++ (GDExtension) or a compute shader behind the same signature, or switch big blocks to larger cells.

## 2026-12-06: Chipped ice goes into a pack, sold at a crate (Avery, design Q1)
- **Decision:** each hit adds litres to your pack (60 L to start). Full pack = can't chip until you walk to the sell crate. $1 per litre.
- **Why:** gives a rhythm (dig, haul, sell, shop) and a natural upgrade target (pack size) later.

## 2026-12-06: Player-hosted co-op via Steam lobbies
- **Decision:** one player hosts; friends join through Steam (GodotSteam + SteamMultiplayerPeer). Offline peer for single-player, ENet for local testing.
- **Why:** free, standard for 4-player co-op, no router setup for players.
- **Rejected:** dedicated servers (ongoing cost, not needed for co-op).

## 2026-12-06: GDScript, standard Godot 4.7.2 build
- **Why:** Godot's built-in language, nothing extra to install, fastest iteration. Performance-critical pieces (ice meshing) may move to C++ GDExtension later behind the same interface.

