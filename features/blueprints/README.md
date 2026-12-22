# Blueprints

Outlines of things to build, placed with the mouse and filled with ice until they are built (Avery). Everything in the build menu works this way. Section 6.25. Generic: the system that owns a thing registers a `BlueprintKind` for it (`automation_kinds.gd`, `machine_kinds.gd`, `rappel_kinds.gd`, `beam_kinds.gd`, `building_kinds.gd`).

**Adding something to build:** register a `BlueprintKind` (cost, limit, `fit`, `refusal`, `build`, `model`) and add a build menu card whose `"pick"` calls `PitSiteAutomation.start_placing(id)`.

| File | Job |
|---|---|
| `blueprint_service.gd` | Host: place (pay: the first of a kind `first_price`, each next one `price_step` more; runs per metre), fill with ice from the pack (E; a run pours on into the run blueprints joined to it), build when full, cancel (X: money and ice back). Save section `blueprints`, reset by a new pit |
| `blueprint_kind.gd` | What one kind is: title, ice, prices, how many, unlocked, where it may go, what it builds, its look |
| `blueprint_placer.gd` | On the local player: the outline follows the mouse, click places it, wheel turns it, Esc or right-click stops, X cancels a blueprint or takes a built thing down (`take_downs`). `AutomationPlacer` extends it |
| `blueprint_aim.gd` | Where the player points, and helpers for a kind's `fit` (floor under the crosshair, foot of a wall, where the look passes a height) |
| `blueprint_ghost.gd` | The outline while placing: the kind's own model, blue or red |
| `blueprint_runs.gd` | Pure helpers: which joined run blueprints one pour of ice runs on into, flat lengths |
| `blueprint_view.gd` | Each blueprint as a glowing blue outline that fills in with the real colours from the bottom up (runs from start to end), rising smoothly; sign and prompt. Read-only, calls `request_fill` |
| `blueprint_look.gd`, `blueprint_solid.gdshader`, `blueprint_ghost.gdshader` | The look: a per-instance cut plane splits the model into the built part (its own colours, a glowing seam) and the outline (see-through, rim-lit, blue; red in the placing preview where it can't go) |
| `blueprint_cheats.gd` | `blueprints_build`, `blueprints_fill`, `blueprints_cancel`, `blueprint_prices` |

**Debug:** F3 panel "Blueprints" (every kind's count and next price, every blueprint's fill).
