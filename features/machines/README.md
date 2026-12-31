# Machines

Things you place or unlock in the open pit to get around and move ice. Section 6.13.

| File | Job |
|---|---|
| `machine_service.gd` | Authority for ladders and the compactor (`request_*` -> `_apply_*` -> `_on_*_applied`); extends `bucket_lift.gd`, the same for the bucket lift |
| `machine_config.gd` (+ `data/pit/machine_config.tres`) | Ladder count and height, lift position, bucket size and trip time, compaction ratio |
| `ladder.gd` | A ladder node: rails, rungs, a climb zone (layer `ladder`), and a backboard you press E on to take it down |
| `machine_view.gd` | Crane, rope, bucket and compactor models with their "press E" spots. Read-only, calls `request_*` |
| `pit_machine_models.gd` | The look of the crane, the bucket and the ice compactor, built with `MeshForge` |
| `machine_kinds.gd` | Blueprint kinds: L places a ladder at the foot of the wall you look at, C the compactor |
| `tether.gd` | On the local player: T and the camp winch pulls you straight up to the deck (Rescue Tether upgrade) |
| `machine_cheats.gd` | `give_machines`, `ladders_clear`, `bucket_send` |

- **Ladder:** reaches from where you stand up past the pit's top edge. Hold W (or Space) to climb, S to go down. Hauler bears stand their own in deep bores (`host_place_bear_ladder`, up to 10, not counted in the team's 6).
- **Bucket lift** (shop, $1,500): stand at the bucket in the pit, press E to tip your pack in and send it up. It sells at the top automatically, so you don't have to climb out with a full pack. Hauler bears use it too when they work deep in the pit near it (`host_load_bucket`).
- **Rescue tether** (shop, $2,500): press T anywhere in the pit to be pulled straight up to camp. For quick trips both ways, see Rappel Hooks (`features/rappel/`).
- **Ice compactor** (shop, $800): press E to squash the loose ice in your pack to free space. Same value, less room. Ice is only squashed once.

**Debug:** F3 "Machines" panel (ladders, bucket phase and load, what's unlocked).
