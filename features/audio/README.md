# Audio

Every sound in the game. Listens to other systems' signals and plays sounds on this PC only. Section 6.34.

| File | Job |
|---|---|
| `sfx.gd` | `Sfx.at(parent, id, where)` and `Sfx.flat(parent, id)`: play one sound, with its limits |
| `sound_loops.gd` | `hold(key, id, at)`: hums that go on while something runs |
| `sound_definition.gd` (+ `data/audio/sounds/*.tres`) | One sound: files, volume, pitch spread, hearing distance, limits, bus |
| `audio_config.gd` (+ `data/audio/audio_config.tres`) | Numbers that aren't about one sound: stride length, wind and echo by depth, how often bears grunt |
| `dig_sounds.gd` | Hits, cracks, motors, saws, a tool hitting a find |
| `footsteps.gd` | Steps, ladder rungs, landings, for every player |
| `camp_sounds.gd` | Money, finds, chests, letters, sunrise and nightfall, death |
| `machine_sounds.gd` | Robots, belts, press, polishers, winches, heater |
| `bear_sounds.gd` | Bears' steps, work and voices |
| `ambience.gd` | Wind, pit air, drips, echo, Bearville's bustle |
| `interface_sounds.gd` | Buttons, tabs, menus |
| `audio_cheats.gd` | `sound <id>`, `sound_counts` |

**Add a sound:** put `<id>_1.ogg` (mono; more variants as `_2`, `_3`) in `assets/audio/<group>/`, copy a `.tres` in `data/audio/sounds/`, set its id and streams, note the source in `docs/CREDITS.md`, then call `Sfx` from the listener that fits.
**Too loud or quiet?** `volume_db` in the sound's `.tres`. **Debug:** F3 "Sound" panel.
