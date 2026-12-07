# Cold cases

Groups of about 5 finds that tell a story (Avery's roadmap). Free every find of a case to close it and get its reward. Section 6.18.

| File | Job |
|---|---|
| `cold_case_definition.gd` (+ `data/cold_cases/*.tres`) | Title, story, the find ids that solve it, reward |
| `cold_case_service.gd` | Works out which cases are closed from `CollectionService.records` (every PC); the host pays the reward once, when the last find is first freed |
| `cold_case_cheats.gd` | `case_close <id>`, `cases` |

The "Cases" tab of the Pit menu (`features/ui/menus/cases_tab.gd`) shows every case, found / missing finds and the reward.

**Add a case:** copy a `.tres` in `data/cold_cases/`, give it a new id and the ids of its finds (`data/specimens/*.tres`). `tests/cold_cases/test_cold_cases.gd` checks every id exists.

**Debug:** F3 "Cases" panel.
