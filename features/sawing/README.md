# Sawing

Saws cut drawn lines, and the ice blocks they cut free (Avery 2026-12-19). Section 6.30 of `docs/ARCHITECTURE.md`.

| File | Job |
|---|---|
| `saw_drawer.gd` | On the local player, while a saw is held: hold the tool button and drag to draw a line on the ice (pit or one block), let go, the saw works along it (`saw_speed`), then `SawService.request_saw_line`. Draws the line. Read-only |
| `saw_service.gd` | Host check of a line (tool owned, length, speed) -> every PC cuts the same grooves (`PitTerrain.saw_line` or `IceBlockService.saw_block`) and makes the same blocks. Crumbs into the pack, messages, grooves announced to finds (`IceService.announce_carve`) |
| `saw_line.gd` | Line math: straighten, blade direction, flat bottom, one `SawSlot` per straight piece |
| `ice_block_service.gd` | The loose blocks: add pieces, split after a cut or chip, drop onto what is below, pick up (E, up to `carry_max_litres`), chip with any tool. Save section `ice_blocks` |
| `ice_block.gd`, `ice_block_grid.gd` | One block's grid (pit space), value per litre, save data |
| `ice_block_view.gd` | Draws one block, its collision (aim, walk) and its E prompt |
| `saw_config.gd` (+ `data/sawing/saw_config.tres`) | Groove width, line limits, block search, carry limit, block price bonus |
| `saw_cheats.gd` | `saw_square [side] [tool]`, `saw_split <id> [tool]`, `blocks_list` |

Outside this folder: the groove shape `features/ice/saw_slot.gd`, piece copying `features/ice/ice_pieces.gd`, the pit's block finder `features/pit/pit_block_finder.gd` (`PitTerrain.saw_line`), saw depth and speed on each tool (`ToolDefinition.saw_depth`, `saw_speed`), wiring `levels/pit_site_sawing.gd`.

**Debug:** F3 "Saw" (lines cut, what the last cut did and how long it took, blocks, drawer state). Screenshots: `tools/saw_shots.gd`. Tests: `tests/sawing/test_sawing.gd`.
- **Hauler bears** carry blocks left on the floor to the bear shop: `IceBlockService.host_take_by_bear` (host) removes the block on every PC and returns its litres and value; the hauler sells it (`features/workers/worker_haulers.gd`).
