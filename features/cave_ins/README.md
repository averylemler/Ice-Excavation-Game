# Cave-ins

Cave-ins and support beams (Avery). Section 6.24.

| File | Job |
|---|---|
| `cave_in_service.gd` | Host: every `check_seconds`, a player deep enough and under an ice roof (a tunnel or cave, not the open pit) and not near a beam or a find may get a cave-in, which it hands to its child node `CaveInCollapse`. Also the beam list (`host_build_beam` from a filled blueprint, `request_remove_beam`). Save section `cave_ins` (beams), reset by a new pit |
| `cave_in_collapse.gd` (+ `cave_in.gd`, one cave-in's countdown) | Host: warning (`warning_seconds`, 12 s; a beam nearby ends it at once: `settled`) -> `falling` (`fall_seconds`; whoever is within `rubble_radius` is trapped: crushed within `crush_radius`, else suffocated) -> `collapsed` (rubble ice on every PC, `PitTerrain.fill_shape`) -> `caught(peer, cause)` (their PC ends the game, see `features/survival`; in co-op they also lose `pack_lost` of their pack) |
| `cave_in_roof.gd` | Pure reading of the ice: roof height, where a ray meets ice, the crack lines |
| `cave_in_effect.gd`, `cave_in_blocks.gd`, `cave_in_sounds.gd` | One cave-in's looks and sounds: spreading cracks, falling bits, creaks, then the blocks that wall you in (placeholder sounds made in code) |
| `cave_in_config.gd` (+ `data/cave_ins/cave_in_config.tres`) | Depth, chance, roof height, warning time, rubble size, crush distance, cooldown, beam radius |
| `cave_in_view.gd` | Draws beams, one `CaveInEffect` per cave-in, camera shake. Read-only. The warning card is `features/ui/hud/cave_in_alert.gd` |
| `support_beam.gd` | One beam (placeholder timber), E to take it down |
| `beam_kinds.gd` | Blueprint kind: a beam on the floor you point at, up to the ice roof |
| `cave_in_cheats.gd` | `cave_in`, `cave_in_risk`, `cave_ins_off`, `beams_clear` |

- Digger bears stand their own beams where their bore opens under a deep roof (`host_place_bear_beam`, up to 12, not counted in the team's).
- Upgrades: **Support Beams** ($1,500, after the Ice Pick: 6 beams), **More Support Beams** ($15,000: 6 more), cave find Spare Beams (+3).

**Debug:** F3 "Cave-ins" panel (beams, next check, cooldowns).
