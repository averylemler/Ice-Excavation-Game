# Cave-ins

Cave-ins and support beams (Avery). Section 6.24.

| File | Job |
|---|---|
| `cave_in_service.gd` | Host: every `check_seconds`, a player deep enough and under an ice roof (a tunnel or cave, not the open pit) and not near a beam or a find may get a cave-in: a warning, then rubble ice fills the spot on every PC (`PitTerrain.fill_shape`). Anyone still under it dies: crushed within `crush_radius` of the spot, buried and suffocated further out (`caught(peer, cause)`; their PC ends the game, see `features/survival`). In co-op they also lose `pack_lost` of their pack. Also the beam list (`host_build_beam` / `request_remove_beam`). Save section `cave_ins` (beams), reset by a new pit |
| `cave_in_config.gd` (+ `data/cave_ins/cave_in_config.tres`) | Depth, chance, roof height, warning time, rubble size, crush distance, cooldown, beam radius |
| `cave_in_view.gd` | Draws beams, falling-ice and dust effects, warning message. Read-only |
| `support_beam.gd` | One beam (placeholder timber), E to take it down |
| `beam_kinds.gd` | Blueprint kind: a beam on the floor you point at, up to the ice roof |
| `cave_in_cheats.gd` | `cave_in`, `cave_in_risk`, `cave_ins_off`, `beams_clear` |

- Digger bears stand their own beams where their bore opens under a deep roof (`host_place_bear_beam`, up to 12, not counted in the team's).
- Upgrades: **Support Beams** ($1,500, after the Ice Pick: 6 beams), **More Support Beams** ($15,000: 6 more), cave find Spare Beams (+3).

**Debug:** F3 "Cave-ins" panel (beams, next check, cooldowns).
