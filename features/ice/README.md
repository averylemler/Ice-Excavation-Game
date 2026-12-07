# Ice

Stores the ice block as numbers, carves organic chips out of it, and keeps the visible mesh and collision in sync. Full explanation: `docs/ARCHITECTURE.md` section 6.1.

| File | Job |
|---|---|
| `ice_volume.gd` | The data: a 3D grid of signed distances (negative = ice). Carving, loose-piece removal, litres removed, save bytes |
| `carve_op.gd` | One carve as tiny, deterministic data (centre, radius, roughness, seed, impact, tool tier) |
| `carve_brush.gd` | Chip shape: a sphere wobbled by seeded noise |
| `ice_carve_result.gd` | What a carve did (litres, value-weighted litres, points too hard to cut, touched grid range and area) |
| `ice_mesher.gd` | Grid -> triangles ("surface nets"). Pure function, runs on worker threads. Also builds the coarse walk collision (`build_walk_faces`, every 2nd grid point) |
| `ice_chunk.gd` | One mesh + two collision shapes: detailed (layer `ice`, tools aim at it) and coarse (layer `ice_walk`, players walk on it) |
| `ice_terrain.gd` | Base class for "ice you can carve": `IceBlock` (levels) and `PitTerrain` (open pit). `IceService` and the specimen code only use this |
| `ice_block.gd` | The block node: owns the data and chunks, schedules rebuilds on worker threads |
| `ice_service.gd` | Authority: validates hits, makes CarveOps, applies them on every PC, credits the pack |
| `ice_debris.gd` | Cosmetic flying chips + crunch sound |
| `ice.gdshader`, `ice_material.tres` | The ice look |
| `ice_config.gd` (+ `data/ice_config.tres`) | Cell size, chunk size, rebuild budget |
| `ice_cheats.gd` | `ice_carve_test` |

**Per-hit log:** `log carve on` in the console (off by default; printing every hit slowed the editor).
**Debug:** F3 "Ice" panel shows carve time, pending rebuilds, triangles, litres left. Wrong amount of money per hit? Check `IceVolume._subtract` (litres). Holes or invisible walls? Check `IceChunk.apply_arrays` and log category `ice`.
