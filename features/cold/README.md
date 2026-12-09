# Cold

Deep cold (Avery: it gets really cold down there; an insulated jacket helps). Section 6.22.

| File | Job |
|---|---|
| `cold_meter.gd` | The local player's warmth: drains below `start_depth` (faster deeper, slower with jackets: stat `cold_drain`), comes back near the surface. Cold slows walking (`PlayerController.speed_scale`); at zero for `freeze_seconds` you hurry back to camp |
| `cold_config.gd` (+ `data/cold/cold_config.tres`) | Depth where it starts, drain per metre, recovery, slow-down, freeze time |
| `cold_cheats.gd` | `warmth <0-100>`, `cold_off` |

- Warmth belongs to each player's own body, like position: each PC runs its own meter; nothing is sent or saved (DECISIONS 2026-12-09 "Deep cold").
- HUD: `features/ui/hud/warmth_bar.gd` (bar bottom left, frosty screen edge).
- Upgrades: **Insulated Jacket** ($1,200, after the Ice Pick, x0.5), **Expedition Parka** ($40,000, x0.5 more); cave finds Miner's Thermos (x0.8) and Frost Lantern (x0.85).

**Debug:** F3 "Cold" panel (warmth, depth, drain here, jacket factor).
