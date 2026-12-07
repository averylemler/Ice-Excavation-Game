# Tools

What the player holds and swings. Section 6.3.

| File | Job |
|---|---|
| `tool_definition.gd` (+ `data/tools/*.tres`) | All tool numbers and ladder position (`tier`). Edit the .tres to retune. Prices are on `data/upgrades/tool_*.tres` |
| `tool_catalog.gd` | Finds a tool by id, lists all tools by tier (`get_ladder()` chipping tools, `get_heat_tools()` hair dryer / heat gun) |
| `tool_user.gd` | Holds one owned tool, switching (wheel, Q, 1-9), swing timing, raycast aim, calls `IceService.request_carve` |
| `tool_models.gd` | Placeholder first-person model per tool, built from shapes |
| `tool_view.gd` | Shows the held tool's model + swing animation (stab, swing, rattle or a heat tool's hum) |

**Heat tools** (`melts = true` in the .tres): smooth melt, worth `water_value_ratio` of ice, kept only with the Water Canister (rule in `IceService._apply_carve`). DECISIONS "Heat tools".

**Debug:** F3 "Tool" panel shows final stats (after upgrades) and last hit point. Cheats `give_tool <id>`, `unlock_tools`.
