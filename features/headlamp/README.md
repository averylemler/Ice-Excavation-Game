# Headlamp

The player's lights deep in the pit (Avery: you shouldn't see more than a few metres down, and an upgrade or two should give you lights). Section 6.28.

| File | Job |
|---|---|
| `headlamp.gd` | Follows the local player's camera (stays in the level when the player is replaced, B-046): a faint glow around you below `on_below`, and a spot beam once the team owns a lamp (stat `headlamp`). Fades on and off |
| `headlamp_config.gd` (+ `data/headlamp/headlamp_config.tres`) | Depth where the lights come on, glow range and energy, beam range, energy and angle per lamp level |
| `headlamp_cheats.gd` | `lamp <0-2|auto>` |

- Upgrades: **Headlamp** ($500, 7 m beam), **Miner's Lamp** ($5,000, after the Headlamp, wide 14 m beam): `data/upgrades/pit/headlamp_1.tres`, `headlamp_2.tres`.
- The darkness itself is the ice shader (`features/ice/ice.gdshader`, pass 4): sunlight fades with depth, lamps don't.
- The lights also come on anywhere at night (`on_at_darkness`, read from `GameSession.day_night`).
- Lights belong to each player's own view, like warmth: nothing is sent or saved.
- Screenshots: `tools/pit_dark_look.gd`.

**Debug:** F3 "Headlamp" panel (level, on, depth, beam and glow numbers).
