# Hearthstar

A star broken into five pieces, one in each environment's lost city (Avery). Every piece the team finds goes into the owl's museum, and once all five are there the Hearthstar lights up. Section 6.37.

| File | Job |
|---|---|
| `hearthstar_service.gd` | Which pieces are found: `request_take_piece(index)`, `has_piece`, `is_whole`; signals `piece_taken`, `completed`; save section "hearthstar" |
| `hearthstar_model.gd` | The pieces, the frame and the rays. `loose_piece(config, index, glow)` for a piece lying in a lost city |
| `hearthstar_stand.gd` | The dais in the museum: frame, pieces, plaque, light |
| `hearthstar_cheats.gd` | F3 "Hearthstar" panel; `hearthstar_piece <1-5 | all>`, `hearthstar_reset` |
| `hearthstar_config.gd` (+ `data/hearthstar/hearthstar_config.tres`) | Colours, sizes, light, words |

Pieces are numbered from 0 in the order of the expeditions: blue, green, amber, red, pink.

**Not in the game yet:** the lost cities. Until they are, only the cheat finds a piece. A city calls `GameSession.hearthstar.request_take_piece(index)` when a player picks its piece up.

Tests: `tests/hearthstar/test_hearthstar.gd`.
