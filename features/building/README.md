# Building

Things the team builds around camp, from the shop's **Building & Decor** tech tree category (Avery 2026-12-20). Section 6.32 of `docs/ARCHITECTURE.md`.

| File | Job |
|---|---|
| `building_service.gd` | Host authority for the list of built pieces `{id, pos, yaw, open, length}`: `request_place` / `request_remove` / `request_toggle` -> `_apply_*` -> `_on_pieces_applied` (whole list). Upgrade check, limits (stats `lamp_count`, `bridge_count`), what a new pit keeps. Save section `building` |
| `building_rules.gd` | Pure math: where a hole cover rests (highest ice under its edges, a hole in the middle), where a bridge starts (deck edge) and ends (past the rim), the bridge's walk boxes for the bears |
| `night_light.gd` | `GameSession.lights`: `works_at_night(spot)` / `is_lit(spot)` from the camp lanterns, lampposts and campfires (stat `lamp_radius`). The level hands it to `AutomationWork.set_rule` |
| `building_view.gd` | Draws every piece: lampposts glow after dark, hole covers tip up when open (then only E hits them), bridges are solid with rails, decor stands. E: take down (lamp, decor) or flip (cover). Read-only |
| `building_placer.gd` | On the local player: the build menu cards call `place(id)`; builds where you look (a bridge: from the deck edge you face), or takes down the piece of that kind in view |
| `build_piece.gd`, `building_config.gd` (+ `data/building/building_config.tres`) | The pieces (id, card text, upgrade, kind, model, limit, footprint, light radius) and the numbers (reach, lamp light, cover size, bridge width) |
| `building_cheats.gd` | `build_list`, `build_here <id>`, `build_toggle <i>`, `build_clear`, `lit_here` |

Outside this folder: models in `core/prop_kit.gd`; the shared night rule `features/automation/automation_work.gd` (robots use it in `RobotService.works_now`; the conveyor thread's machines use it too); wiring `levels/pit_site_building.gd` (build menu cards, Decor sub-menu, nightfall hint, bridge walk boxes for `WorkerPaths.set_walk_surfaces` once the bears' walk grid has it); upgrades `data/upgrades/building/*.tres`, `data/upgrades/hole_covers.tres`.

**Debug:** F3 "Building" (counts and limits per piece, lights shown). Tests: `tests/building/test_building.gd`. Screenshots: `tools/upgrade_look_shots.gd`.
