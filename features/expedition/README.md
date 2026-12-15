# Expedition

Avery: after you claim a pit's giant final find, you start a **new expedition in a new location** with a different giant find. The museum (collection), Bearville, money and tools carry over. Prestige may come later; it is not built. Section 6.21.

| File | Job |
|---|---|
| `expedition_service.gd` | Host-owned state: expedition number, the giant find picked for it, past expeditions. `request_next_expedition()` works once this pit's final find is claimed; then it asks `PitService` for a new pit. Saved as section `expedition`, sent to joining players |
| `expedition_site.gd` (+ `data/expedition/sites/*.tres`) | One site: name, one-line blurb, sky, fog and sun |
| `expedition_config.gd` (+ `data/expedition/expedition_config.tres`) | The sites in visiting order (wraps after the last), banner time |
| `expedition_look.gd` | Applies a site's sky, fog and sun to the level |
| `expedition_cheats.gd` | F3 "Expedition" panel; `expedition_next`, `expedition_claim`, `expedition_missing` |

**Which finds a pit holds** is `features/pit/pit_find_plan.gd` (Avery: every regular find collected after 2 to 3 expeditions, never all in one): each pit holds at most `max_kind_share` of the kinds, each kind is buried at most once per pit (Avery: no duplicates in a level), kinds not collected yet are buried first, and each layer gets at least its pool / `expeditions_to_find_all` spots. Numbers in `data/pit/pit_config.tres` (Expeditions). The list of missing kinds is frozen when the pit starts (`PitService.wanted`, saved with the seed). Tests: `tests/pit/test_find_spread.gd` (also with 150 stand-in kinds, Avery's target).

**Giant final finds** (Avery chose a separate hall): one per expedition, never the one just claimed, ones not found yet first. They are not part of the 2 to 3 expedition promise; the museum shows them in their own hall.

**Flow:** claim the giant find -> Tab > Expedition > "Start expedition N" -> `request_next_expedition()` -> host `_apply_next_expedition()` -> `_on_expedition_applied()` on every PC (`expedition_started`: banner, new sky) -> `PitService.request_new_pit()` -> new pit with `host_final_for_new_pit()` and the missing kinds.

**Debug:** F3 "Expedition" panel. Tests: `tests/expedition/test_expedition.gd`.
