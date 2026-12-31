# Museum

The owl curator's **walk-in museum** (Avery: "a building that you can walk into, and there's stands for each item, smaller stands for the smaller items and large stands for the larger items ... each with a label, and maybe some information on when that item was found, or the quality of it"). Replaced the find board on 2026-12-09. Section 6.20.

It curves along the pit's edge on the snow just past the rim (Avery: "organically shaped around the pit"), its door in the middle facing the camp, at the end of a boardwalk from the camp deck (direction `walkway_degrees` in `data/pit/pit_config.tres`; no mounds are raised across the boardwalk). Inside:

- **Entrance hall** with the owl just inside the door. The owl "buys" each freed find (the money is the find's bonus, paid by `SpecimenService`) and announces it.
- **Under the chandelier**, open floor with a wing to each side, and the Hearthstar (`features/hearthstar/`) across from the door.
- **Tables** along both side walls with the small finds (ice block under `small_max`, 3 per table).
- **Podiums** in rows for the medium finds.
- **Large stands** down the middle for the large finds (from `large_min`).
- **Giant Finds Hall** behind an arch at the end of the left wing: a long low stand for each giant final find, shown at real size, "life-size" (Avery chose a separate hall: one giant find per expedition, outside the 2 to 3 expedition promise).

The building is a European hall made of ice (Avery: "arched windows and high ceilings, with a chandelier in the middle, but all made out of ice"). It is made in code because it grows with the collection. It is planned straight (hall space) and then bent along the rim. The ice takes the colour of the expedition: blue, green, amber, red, pink.

Every stand is there from the start with a "?" until the find is collected, so you can see what is still missing. Labels show the name, the date and expedition it was first found, its best quality (% and a word: Pristine, Fine, Good, Worn, Damaged) and how many times it was found. A freed find rises out of the ice and flies over to its stand. With many finds (Avery's target is 150 + 5 giants) the hall adds lanes of podiums and large stands and grows wider instead of longer than `max_hall_length`.

| File | Job |
|---|---|
| `museum.gd` | Places the museum past the rim (moves with the pit's size), builds it, fills the stands from `CollectionService`, flies freed finds in, the owl's lines |
| `museum_site.gd` | Pure math: where the door is and how the halls curve along the rim |
| `museum_layout.gd` | Pure math: which stand each find gets (`kind_of`) and where every stand and table goes; hall sizes |
| `giant_rows.gd` | Where the giants stand at real size, and how long their hall must be |
| `museum_building.gd` | Puts the ice hall together: entrance, both halls, round ends, the arch between them, floor, lamps, tables, the boardwalk |
| `museum_solids.gd` | Floors and walls players bump into in the bent halls |
| `look/hall_bend.gd` | Bends hall space along a curve |
| `look/hall_end.gd` | The round ends with half a dome |
| `look/museum_entrance.gd` | The entrance hall between the front and the main hall |
| `look/museum_tint.gd` (+ `data/museum/tints/`) | The ice's colours on one expedition |
| `look/hall_shell.gd` | One vaulted hall: windowed side walls, ribs, pilasters, roof, buttresses. Used for both halls, bay by bay |
| `look/arched_wall.gd` | One wall with arched openings, mouldings, window tracery, panes and sun shafts; the kinds of ice |
| `look/museum_facade.gd` | The front: portico, pediment with the owl, doorway, fan window, turrets |
| `look/ice_chandelier.gd` | The chandelier and the crystal wall lamps |
| `look/museum_stands.gd` | Podiums, large stands, plinths, tables, plaques |
| `look/museum_light.gd` | Follows the sun and the time of day (`Museum.follow_light`) |
| `look/hall_mesh.gd` | Collects triangles into one mesh per material |
| `look/*.gdshader` (+ `data/museum/museum_*.tres`) | Ice, window panes, sun shafts; crystals use the ice shader |
| `museum_exhibit.gd` | One stand: its stand, the model or "?", the label (`label_text`) |
| `owl_curator.gd` | The snowy owl (Tripo model or shapes), head turning, speech bubble |
| `museum_config.gd` (+ `data/museum/museum_config.tres`) | Hall sizes, stand sizes and spacing, size limits, model sizes, owl lines, flight timing |
| `museum_cheats.gd` | F3 "Museum" panel; `museum_visit`, `owl_say <text>` |

Read-only: listens to `CollectionService.collected` / `reset` and `SpecimenService.specimen_freed`, changes no game state.

**Debug:** F3 "Museum" panel (on display, stand counts, building size). Screenshots: `tools/museum_shots.gd`. Tests: `tests/museum/test_museum_hall.gd`, `tests/collection/test_collection.gd`, `tests/expedition/test_expedition.gd`.
