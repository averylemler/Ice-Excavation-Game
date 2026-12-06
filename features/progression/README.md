# Progression (levels and compendium)

Which find is being dug, which levels are unlocked, and the compendium records.

| File | Job |
|---|---|
| `level_list.gd` (+ `data/progression.tres`) | The level order. Reorder or add finds here, no code |
| `progression_service.gd` | Authority: `request_start_level`, unlocks, compendium records (best condition, times freed, first date) |
| `progression_cheats.gd` | `unlock_all_levels`, `level <n>` |

**Flow:** freeing a find records it (host) and unlocks the next level. The player keeps mining for cash, then opens the Dig menu (Tab) and presses **Next dig**. `level_started` fires on every PC and `levels/dig_site.gd` rebuilds the block and specimen.

**Add a new find:** make a placeholder scene in `features/specimen/placeholder/` (spheres, capsules, cylinders, boxes; root uses `specimen.gd`; no scaling), a `data/specimens/<id>.tres`, and add it to `data/progression.tres`.
