# Blueprints

Paid outlines of things to build, filled with ice until they are built (Avery). Section 6.25. Generic: the system that owns a thing registers a `BlueprintKind` for it (automation does it in `features/automation/automation_kinds.gd`), so other systems (decor, buildings) can use it too.

| File | Job |
|---|---|
| `blueprint_service.gd` | Host: place (pay: the first of a kind `first_price`, each next one `price_step` more; runs per metre), fill with ice from the pack (E; a run pours on into the run blueprints joined to it), build when full, cancel (X: money and ice back). Save section `blueprints`, reset by a new pit |
| `blueprint_kind.gd` | What one kind is: title, ice, prices, how many, unlocked, where it may go, what it builds, its look |
| `blueprint_runs.gd` | Pure helpers: which joined run blueprints one pour of ice runs on into, flat lengths |
| `blueprint_view.gd` | Each blueprint as a glowing blue outline that fills in with the real colours from the bottom up (runs from start to end), rising smoothly; sign and prompt. Read-only, calls `request_fill` |
| `blueprint_look.gd`, `blueprint_solid.gdshader`, `blueprint_ghost.gdshader` | The look: a per-instance cut plane splits the model into the built part (its own colours, a glowing seam) and the outline (see-through, rim-lit, blue; red in the placing preview where it can't go) |
| `blueprint_cheats.gd` | `blueprints_build`, `blueprints_fill`, `blueprints_cancel`, `blueprint_prices` |

**Debug:** F3 panel "Blueprints" (every kind's count and next price, every blueprint's fill).
