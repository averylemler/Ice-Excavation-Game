# Collection

Every kind of find the team has ever freed, across pits and expeditions. Section 6.16. Shown in the walk-in museum (`features/museum/`); cold cases (`features/cold_cases/`) are worked out from these records; new pits bury the kinds still missing first (`missing_ids`, see `features/pit/pit_find_plan.gd`).

| File | Job |
|---|---|
| `collection_service.gd` | Records per kind: times freed, best condition, first-found time and expedition (stamped by the host). Host records on `SpecimenService.specimen_freed`, every PC gets it; saved as section `collection`, sent to joining players. `regular_progress()` / `giant_progress()` for the museum's completion |
| `find_models.gd` | Display copies of find models (no gameplay parts) and their visible size, used by the museum and the chamber |
| `collection_config.gd` (+ `data/collection/collection_config.tres`) | Which folder holds every find |
| `collection_cheats.gd` | `collect_all`, `collect <id>`, `collection_clear` |

**Debug:** F3 "Collection" panel.
