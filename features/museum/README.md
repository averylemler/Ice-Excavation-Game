# Museum

The owl curator's museum on the side of the camp deck (Avery: "already built off to the side of camp"). Section 6.20.

It is a small columned building put up around the find board (`features/collection/find_board.gd`), so the board is the museum's display wall and every freed find flies into the museum. The owl "buys" each find: the money is still the find's bonus, paid by `SpecimenService` when it is freed, and the owl announces it in a speech bubble ("Hoo! A Frozen Fish! I'll buy it for $120..."). Now and then it greets visitors.

| File | Job |
|---|---|
| `museum.gd` | The building (sized from the board's own meshes, a child of the board so it moves with it), the owl's perch, the buy and idle lines |
| `owl_curator.gd` | The snowy owl's placeholder model (round glasses), head turning, speech bubble |
| `museum_config.gd` (+ `data/museum/museum_config.tres`) | Room sizes, where the owl stands, what it says, timings |
| `museum_cheats.gd` | F3 "Museum" panel; `museum_visit`, `owl_say <text>` |

Read-only: listens to `SpecimenService.specimen_freed`, changes no game state.
