# Day and night

The day and night cycle (Avery: 12 minutes of day, then 12 minutes of night). Section 6.29.

| File | Job |
|---|---|
| `day_night_service.gd` | The clock. Host authority for `elapsed` (seconds since the first sunrise); every PC advances its own copy and the host re-sends its time every `sync_seconds`. `day()`, `is_night()`, `darkness()` (0 day .. 1 night), `sun_progress()`, signals `day_started`, `night_started`, `dusk_near`; `host_skip_to_sunrise()` when everyone sleeps (`features/survival/sleep_service.gd`). Saved as section `day_night` |
| `day_night_look.gd` | Pure helper: the site's sky, fog and sun by day, a low orange sun and warm horizon at dusk and dawn, a dark sky and dim blue moon at night, and the ice's glow (`sky_light` in `features/ice/ice.gdshader`) |
| `day_night_view.gd` | Every PC: applies the look a few times a second, camp lanterns after dark, the HUD clock, messages at dusk, nightfall and sunrise |
| `day_clock.gd` | The small clock in the top-right corner ("Day 2  14:30  (sunset in 3 min)") |
| `day_night_config.gd` (+ `data/daynight/day_night_config.tres`) | Day and night length, twilight, start time, sun swing, night colours, moon, lanterns |
| `day_night_cheats.gd` | `time <dawn|morning|noon|dusk|night|midnight|seconds>`, `time_speed <x>` |

- Made and wired by `levels/pit_site_expedition.gd` (the site look and the time of day go together).
- A day starts at sunrise. Bears are paid at sunrise (`WorkerService._on_sunrise`).
- The Headlamp's lights come on anywhere when it is dark outside (`on_at_darkness` in `data/headlamp/headlamp_config.tres`).
- A jump of the clock (load, join, cheat) fires no sunrise, so nobody is paid twice. Sleeping through the night does fire it: a new day.
- Nights are deadly without a jacket (`features/cold`, `features/survival`).
- Screenshots: `tools/daynight_shots.gd`.

**Debug:** F3 "Day / night" panel (day, clock, darkness, seconds to sunset / sunrise).
