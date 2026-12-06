# Upgrades

What the team has bought and the final stats. Section 6.6.

| File | Job |
|---|---|
| `upgrade_definition.gd`, `stat_modifier.gd` (+ `data/upgrades/*.tres`) | Upgrade data |
| `stat_ids.gd` | Names of stats upgrades can change |
| `stat_block.gd` | Pure math: final = (base + adds) x multiplies |
| `upgrade_service.gd` | `request_buy`, owned list, `get_tool_stats` |
| `upgrade_cheats.gd` | `unlock_upgrade <id>` |

**Add an upgrade:** copy `data/upgrades/sharpened_pick.tres`, change id/cost/modifiers. No code needed.
