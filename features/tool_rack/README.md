# Tool rack

Take tools off the hotbar (Avery 2026-12-20): hang them on the tool rack beside the tool shop, sell them back to the shop, or delete them. Section 6.31 of `docs/ARCHITECTURE.md`.

| File | Job |
|---|---|
| `tool_rack_service.gd` | Host authority: which owned tools hang on the rack (team-wide, saved as section `tool_rack`), selling back (`sell_back_ratio` of the shop price) and deleting. Selling or deleting gives the tool's upgrade back (`UpgradeService.host_revoke`), so the shop sells it again. Starter tools can only be stored; the hotbar always keeps one digging tool |
| `tool_rack_view.gd` | The rack itself (placeholder shapes, a child of the shop table), the stored tools on its pegs, E prompt |
| `tool_rack_panel.gd` | The screen E opens: one row per tool, Hang on the rack / Take back, Sell (price), Delete (asks once more). Read-only |
| `tool_rack_config.gd` (+ `data/tool_rack/tool_rack_config.tres`) | Sell-back share, where the rack stands next to the shop, its size and colours |
| `tool_rack_cheats.gd` | `rack_store <id>`, `rack_take <id>`, `tool_sell <id>`, `tool_delete <id>`, `rack_open` |

Outside this folder: the hotbar leaves racked tools out (`ToolUser.owned_tools`, signal `hotbar_changed`, read by `features/ui/hud/tool_bar.gd`), `UpgradeService.host_revoke` / signal `upgrade_revoked`, wiring `levels/pit_site_tool_rack.gd`, save section in `features/save/save_service.gd`.

**Debug:** F3 "Tool rack" (rack, hotbar, sell-back share). Tests: `tests/tool_rack/test_tool_rack.gd`.
