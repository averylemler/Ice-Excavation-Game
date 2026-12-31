# Pit (open pit prototype)

One big round pit (Standard: an irregular circle about 31 to 39 m across, inside a 40 x 40 m grid; Small and Large sizes too), 23.5 m deep in 7 layers, with finds buried at random spots by layer
and a few raised mounds near camp that each hold a small starter find.
Camp sits on an island you can dig around and under but not into.
Full explanation: `docs/ARCHITECTURE.md` section 6.12.

| File | Job |
|---|---|
| `pit_config.gd` (+ `data/pit/pit_config.tres`) | Pit size, cell size, chunk size, camp island, posts, the list of layers |
| `pit_outline.gd` | The round rim (wider going down, `PitConfig.rim_scale`): radius in any direction, distance to the rim, cached per-column radii and per-chunk INSIDE / EDGE / OUTSIDE states for the untouched ice and the rock skin |
| `pit_size.gd` | One pit size (Small, Standard, Large): grid size and rim radius. `PitConfig.use_size()` switches to it when a pit starts |
| `pit_launch.gd` | The title screen's choice for the pit level: continue the save or start a new pit of a size |
| `pit_layer.gd` | One layer: thickness, tool tier needed, how hard it is to dig (`hardness`), value per litre, colour, which finds can appear and how many |
| `pit_mounds.gd` | The raised mounds of ice near camp: where they go (from the seed), their shape (drift-like height field), where their find sits, where the "Dig here" sign stands |
| `pit_layout.gd` | Places finds from a seed: about one per `find_spacing` x `find_spacing` m per layer, spread apart, and picks the giant final find for the chamber (same seed = same layout on every PC). Only the seed is saved and synced |
| `pit_service.gd` | Authority: `request_new_pit` -> `_apply_new_pit` -> `_on_pit_applied`; signal `pit_started(seed, fresh)` |
| `pit_store.gd` | The ice as data, stored sparsely: only changed 16-cell chunks keep numbers; dug-out chunks shrink to an "all air" marker |
| `pit_volume.gd` | A `PitStore` that can be cut: chips, saw cuts, find hollows, copies for worker threads |
| `pit_cut_shape.gd` | The cutting loop for one chip or find hollow. Checks blocks of points first so it skips empty space and fills solid insides without noise |
| `pit_rules.gd` | What can be cut: rock skin along the round rim and the floor, camp posts, layers too hard for the tool (except inside a find's soft zone). Value per layer |
| `pit_region.gd` | A dense copy of part of the pit (an `IceVolume`), so the normal mesher and loose-piece code work on it |
| `pit_volume_codec.gd` | Save bytes for the pit volume (zstd) |
| `pit_meshes.gd` | Base of the node: chunk meshes, swapping finished ones in, the flat sheets |
| `pit_terrain.gd` | The node (an `IceTerrain`): carving, raising mounds, what tools may cut |
| `pit_dug_map.gd` | Top-down map of dug ice (shallowest dug run per 0.24 m column) for the ice shader, so your digging shows through the ice; leaves out find hollows and caves |
| `pit_mesh_queue.gd` | Which chunks need a new mesh and the worker jobs that build them: chips first, then the rest of a new or loaded pit a few at a time, nearest first |
| `pit_surface.gd` | One flat sheet for the untouched surface, so 1,000 untouched chunks cost one mesh; a second one draws the ice's underside |
| `pit_stuck_guard.gd` | Lifts the local player out if they end up inside the ice (eyes in solid ice for 1 s) |
| `pit_chamber.gd` | The cave under the pit: a rock bowl from the rim down to a small floor, lamps, the life-size final find (made the first time it is seen), the claim plaque and the rope back up |
| `pit_surroundings.gd` | Snowy ground around the round rim, the rock wall following it (leaning out as the pit widens), the camp deck and posts |
| `pit_cheats.gd` | `pit_new`, `pit_seed`, `pit_finds`, `pit_goto_find`, `pit_shaft`, `pit_carve_test` |

**Debug:** F3 "Pit" panel (seed, finds and where they are) and the "Ice" panel (changed chunks, MB, carve and mesh-swap time, pending rebuilds, buried hollows drawn only near the camera).
**"Too hard" messages:** `PitTerrain.blocked_message`. Wrong layer or tier? Check `data/pit/pit_config.tres` and `PitRules.is_protected`.
**Speed:** `tests/perf/test_pit_performance.gd` prints chip cost per tool, worst frame while digging, memory and save size.
