# Tools

What the player holds and swings. Section 6.3.

| File | Job |
|---|---|
| `tool_definition.gd` (+ `data/tools/*.tres`) | All tool numbers. Edit the .tres to retune |
| `tool_catalog.gd` | Finds a tool by id |
| `tool_user.gd` | Swing timing, raycast aim, calls `IceService.request_carve` |
| `tool_view.gd` | First-person placeholder pick + swing animation |

**Debug:** F3 "Tool" panel shows final stats (after upgrades) and last hit point. Cheat `give_tool <id>`.
