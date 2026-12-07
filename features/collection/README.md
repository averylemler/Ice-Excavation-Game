# Collection

Every kind of find the team has ever freed, across pits, and the board at camp that shows them (Avery: freed finds fly out of the ice onto a board). Section 6.16. Cold cases (`features/cold_cases/`) are worked out from these records.

| File | Job |
|---|---|
| `collection_service.gd` | Records (times freed, best condition) per kind of find. Host records on `SpecimenService.specimen_freed`, every PC gets it; saved as section `collection`, sent to joining players |
| `find_board.gd` | The board at camp: a slot per kind of find, "?" until found, then a small copy of its model and its name. `fly_in(find)` lifts a freed find out of the ice and flies it to its slot |
| `collection_config.gd` (+ `data/collection/collection_config.tres`) | Where the board stands, slot size, columns, flight timing |
| `collection_cheats.gd` | `collect_all`, `collect <id>`, `collection_clear` |

**Debug:** F3 "Collection" panel.
