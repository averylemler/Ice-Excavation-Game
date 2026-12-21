# Upgrades

What the team has bought and the final stats. Section 6.6.

| File | Job |
|---|---|
| `upgrade_definition.gd`, `stat_modifier.gd` (+ `data/upgrades/*.tres`) | Upgrade data |
| `stat_ids.gd` | Names of stats upgrades can change |
| `stat_block.gd` | Pure math: final = (base + adds) x multiplies |
| `upgrade_service.gd` | `request_buy`, owned list, `get_tool_stats`, `host_revoke` (a tool sold or deleted at the tool rack) |
| `upgrade_cheats.gd` | `unlock_upgrade <id>`, `unlock_tools`, `unlock_category <id>` |
| `tech_category.gd`, `tech_tree_config.gd` (+ `data/tech_tree/tech_tree_config.tres`) | Tech tree categories (order, colour, paths like Bears / Robots) and card sizes |
| `tech_tree_layout.gd` | Pure math: where each card of a category goes (one column right of the upgrade it needs) |

**Add an upgrade:** copy `data/upgrades/sharpened_pick.tres`, change id/cost/modifiers, and set `category` (and `branch` for Tools / Automation) so it shows in the tech tree. No code needed.
