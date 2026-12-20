# Survival (death and sleeping)

Dying and sleeping (Avery: during the night a player without a jacket risks death; ice collapsing on or around you can kill you by suffocation or injury; death ends the game and you restart from the most recent save; you can sleep through the night in the tent, E on the sleeping bag). Section 6.30.

| File | Job |
|---|---|
| `player_death.gd` | The local player's death: `die(cause)` (`&"cold"`, `&"crushed"`, `&"suffocated"`), the game-over heading and hint per cause. Alone it holds every save (`SaveService.hold_saves`) so the last save is the way back; in co-op the dead player wakes up at camp. Per-PC, nothing sent or saved |
| `sleep_service.gd` | Host: who is in the sleeping bag (`request_sleep(true/false)` -> `_apply_sleep` -> `_on_sleepers_applied`). Once everyone is in, `DayNightService.host_skip_to_sunrise()` (a fresh sunrise: bears are paid), `_on_slept_applied` on every PC, and the game is saved. Allowed at night and from `sleep_before_sunset` before it |
| `sleep_view.gd` | Local: E on the bag fades the screen dark, asks to sleep, "Waiting for the others (1 of 2), E to get up" in co-op, "Good morning! Day N" and fades back in |
| `sleeping_bag.gd` | The bag in the tent (placeholder shapes, an `Interactable`). Also the tent's warm spot for the `ColdMeter` |
| `survival_config.gd` (+ `data/survival/survival_config.tres`) | Bag spot and look, when you may sleep, fade times, the death screen colour |
| `survival_cheats.gd` | `die <cold|crushed|suffocated>`, `sleep`, `wake` |

- Wired into the level by `levels/pit_site_survival.gd` (`PitSiteSurvival`), which also connects the killers: `ColdMeter.froze_to_death` (features/cold) and `CaveInService.caught(peer, cause)` (features/cave_ins).
- Game-over card: `features/ui/menus/game_over_screen.gd`. Alone the game pauses behind it; "Load last save" reloads the level (which loads the save file), or "Start over" with a new pit of the same size when there is no save yet; "Quit to the title screen" leaves without saving.
- Night cold numbers (`night_drain`, `night_proof_upgrades`, `shelter_radius`) are in `data/cold/cold_config.tres`; the crush distance (`crush_radius`) in `data/cave_ins/cave_in_config.tres`.
- Saves happen every 2 minutes, when a find is freed, on quit, and now every time you sleep through a night.

**Debug:** F3 "Survival" panel (dead, cause, deaths, saves held, who is asleep, can sleep now). Reproduce: `time night`, `warmth 1` (outside the tent, no jacket) to freeze; `cave_in` under a deep roof; `die crushed`; `sleep`.
