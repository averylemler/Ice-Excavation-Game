# Speed test

Plays the same six places the same way in every version, writes down how fast the game was, and shows when something got slower. Architecture section 6.34. The chart page is `docs/speed/index.html`.

| File | Job |
|---|---|
| `speed_target.gd`, `data/speed_test/speed_target.tres` | The computer we aim for (**a placeholder for now**), pass and warn limits, seconds per place, pit seed |
| `speed_runner.gd` | Plays every place in `PLACES`, returns one result |
| `speed_rig.gd` | Loads the pit, digs rooms, walks and turns the player |
| `speed_probe.gd` | Measures one place, frame by frame |
| `speed_scenario.gd`, `scenarios/` | What happens in each place |
| `speed_result.gd` | Format of a result; no names or paths in it |
| `speed_history.gd` | Joins repeats, compares versions, marks runs made on a busy computer |
| `speed_test_screen.gd` / `.tscn` | The test inside the game, with a Copy button |
| `speed_cheats.gd` | Cheat `speed_test`, F3 panel |

## Use it

- **In the game:** `~`, type `speed_test`. About two minutes. The player's own pit is saved first and not touched.
- **After a big change:** `GODOT=/path/to/godot tools/speed_test.sh "What changed"`. Commit first, so the run gets the commit's name. It adds the run to `docs/speed/history.json`, prints what got slower, and rebuilds the page. Nothing else may run on the computer meanwhile.
- **A result pasted from the game:** save it as a file, then `godot --headless --path . -s res://tools/speed_report.gd -- version=... label="..." file.json`.
- **A real target:** edit `data/speed_test/speed_target.tres` and turn `is_placeholder` off, then run `tools/speed_report.gd` with no files to rebuild the page.
- **A new place:** a script in `scenarios/` and a line at the END of `PLACES` (all places share one pit, so the order matters).

## The numbers

| Name | What | Cloud computer (no graphics card) |
|---|---|---|
| `work_ms` | Average time of the game's own work in a frame (scripts, physics, ice) | Compare with other cloud runs only |
| `stutter_ms` | The same in the slowest 1 frame of 100 | Same |
| `worst_ms` | The slowest frame | Noisy; not on the page |
| `chunks_rebuilt`, `memory_mb` | Ice chunks meshed; memory in use | Good |
| `draw_calls`, `triangles` | Drawn in a typical frame | Good, within a few percent |
| `frame_ms`, `slow_frame_ms`, `gpu_ms`, `draw_setup_ms` | Whole frame, slowest 1 in 100, graphics card, preparing the drawing | Never recorded there |
| `new_pit_ms`, `all_ice_ms` | Making a pit: until you can play; until all ice is meshed | Compare with other cloud runs only |
| `yardstick_ms` | A fixed sum the game can't change. Slower than usual = the computer was busy | |

Runs are compared only if processor, graphics card, window size and graphics level are all the same.

## Debugging

- `tools/speed_test.gd -- only=digging pictures=/tmp/pics` plays one place and saves a picture of it (needs a window or `xvfb-run`).
- A place missing from a run: its script did not load in that version (`tools/compile_check.gd`).
