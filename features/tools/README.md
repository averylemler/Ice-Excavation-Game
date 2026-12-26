# Tools

What the player holds and swings. Section 6.3.

| File | Job |
|---|---|
| `tool_definition.gd` (+ `data/tools/*.tres`) | All tool numbers, ladder position (`rank`) and the hardness it cuts (`tier`, compared with each pit layer's `min_tool_tier`), beam length, animation (`motion`). Edit the .tres to retune. Prices are on `data/upgrades/tool_*.tres` |
| `tool_catalog.gd` | Finds a tool by id, lists all tools by rank (`get_ladder()` chipping tools, `get_heat_tools()` hair dryer to thermal lance) |
| `tool_user.gd` | Holds one owned tool from the hotbar (tools on the tool rack, `features/tool_rack`, are left out), switching (wheel, Q, 1-9), swing timing, raycast aim, calls `IceService.request_carve` |
| `tool_models.gd` | The model of each tool, built in code with `MeshForge` (`core/look/`) and kept: `hand_tool_models.gd`, `power_tool_models.gd`, `heat_tool_models.gd`. Working end up, front toward -X. How it sits in the hand: `held_degrees`, `held_offset` in the .tres |
| `tool_view.gd` | Shows the held tool's model + swing animation (stab, swing, rattle or a heat tool's hum) |

**Pack share** (`pack_share` in the .tres): late tools put only part of each chip into the pack (DECISIONS "Late tools keep part of each chip").

**Beam tools** (`beam_length > 0`: ice auger, steam lance, thermal lance, mining laser): the chip is a capsule from the hit into the ice (`CarveOp.length` / `axis`). DECISIONS "Late-game tools and beams".

**Heat tools** (`melts = true` in the .tres): smooth melt, worth `water_value_ratio` of ice, kept only with the Water Canister (rule in `IceService._apply_carve`). DECISIONS "Heat tools".

**Debug:** F3 "Tool" panel shows final stats (after upgrades) and last hit point. Cheats `give_tool <id>`, `unlock_tools`.
