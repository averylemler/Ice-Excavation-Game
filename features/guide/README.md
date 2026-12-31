# Guide (the first 30 minutes)

Teaches a new player the game (Avery, 2026-12-25): the polar bear leads the first dig, the next goal is always on screen, and each new thing gets a hint the first time it turns up. Section 6.36.

| File | Job |
|---|---|
| `guide.gd` | Picks the next goal: the first `GuideGoal` in `data/guide/goals/` (file name order) that isn't done, or an urgent one that applies now (the first nights) |
| `guide_goal.gd` | One goal: what it measures, its words, key, place, what the bear says |
| `guide_facts.gd` | Reads the game's state to tell if a goal is done and how far along it is |
| `guide_bear.gd` | Moves the bear while it leads: greets the player, walks ahead, waits and waves, shows how to dig, goes home |
| `guide_path.gd` | Pure math: the bear's way over the surface, around mounds, holes and camp props |
| `goal_marker.gd` | The gold arrow over the goal's place |
| `guide_hint.gd`, `guide_hints.gd` | First-time hints (`data/guide/hints/`): queue, one at a time, danger first |
| `guide_triggers.gd` | Turns service signals into hint events |
| `guide_config.gd` (+ `data/guide/guide_config.tres`) | Distances, speeds, times |
| `guide_cheats.gd` | `guide_skip`, `guide_reset`, `guide_hint <id>`, F3 "Guide" panel |

Cards: `features/ui/hud/goal_card.gd` (top left), `hint_card.gd` (top right). Wiring and places: `levels/pit_site_guide.gd`. On and off: Settings (`GameSettings.next_goal`, `first_hints`, `seen_hints`, on this PC).

**Nothing is saved or sent.** Goals are measured from the shared game state, so an old save starts at the right goal and co-op friends see the same one. Each PC moves its own bear.

**Add a goal:** a `.tres` in `data/guide/goals/`; the number in its name is its place. **Add a hint:** a `.tres` in `data/guide/hints/` with the trigger `buy:<upgrade id>` or an event from `guide_triggers.gd`.

**The bear** is the one from the stand, borrowed with `VillageView.lend_bear()` and given back with `take_back_bear()`. Selling works while it is away. Building comes first: when there is something to build (`VillageView.bear_wanted`) the guide gives it back at once.

**Look at it without playing:** `tools/guide_shots.gd` (pictures or a film). Tests: `tests/guide/`.
