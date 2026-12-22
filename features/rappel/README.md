# Rappel

Ropes the team hangs over an edge to get down and back up quickly. Section 6.17.

| File | Job |
|---|---|
| `rappel_service.gd` | Authority for the rope list (`request_*` -> `_apply_*` -> `_on_*_applied`), save and late-join data |
| `rappel_config.gd` (+ `data/pit/rappel_config.tres`) | Upgrade id, rope limit, climb speed, smallest drop, how far ahead to look for an edge |
| `rope.gd` | One rope: hook stake, rope, climb zone (layer `ladder`, meta `climb_speed`), hook you press E on to pull it up |
| `rappel_view.gd` | Draws every rope from the service. Read-only, calls `request_remove_rope` |
| `rappel_kinds.gd` | Blueprint kind: finds the first edge the way you point and hangs the rope over it |
| `rappel_cheats.gd` | `give_hooks`, `rope_here`, `ropes_clear` |

- **Rappel Hooks** (shop, $3,000): up to 4 ropes. Press H, point past an edge, click, fill it with ice (E).
- Climb like a ladder: W or Space up, S down, let go to hang. Ropes are about 2.3x faster than ladders.

**Debug:** F3 "Rappel" panel (hooks owned, ropes and their length).
