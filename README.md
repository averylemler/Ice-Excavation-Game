# Ice Excavation (working title "Frostbound")

Co-op first-person game: chip a frozen creature out of a block of ice, sell the ice, buy better tools.
Built in **Godot 4.7.2** with GDScript. Milestone 1 = playable single-player prototype.

## Play it

1. Install **Godot 4.7.2** (standard version, not ".NET") from https://godotengine.org/download/archive/4.7.2-stable/
2. Download this repository (green **Code** button > **Download ZIP**, then unzip), or clone it.
3. Open Godot, click **Import**, pick the `project.godot` file in this folder, then **Import & Edit**.
   The first import takes a minute.
4. Press **F5** (or the play ▶ button, top right).

| Key | Does |
|---|---|
| W A S D / Space / Shift | Move / jump / sprint. Low steps are walked up; hold Space against a chest-high ledge to climb it |
| Mouse, left click (hold) | Look, chip ice |
| Mouse wheel, Q, or 1-9 | Switch tool. You keep every tool you buy: big ones for bulk ice, the toothpick for crevices next to the find |
| Tab | Dig menu: progress, Next dig, Get unstuck, replay levels, compendium |
| E | Sell at the brown crate, open the shop at the blue table |
| Esc | Free the mouse (click to grab it again) |
| F3 | Debug overlay |
| ~ | Cheat console (type `help`) |

Your game saves automatically (on quit, every 2 minutes, and when a find is freed).
Cheats for testing: `unlock_all_levels`, `level 7`, `add_money 100000`, `specimen_reveal 90`. Type `save_delete` in the console and restart to begin fresh.

## Run the tests

```
godot --headless --path . -s res://tests/run_tests.gd
```

## Where things are

Start with `docs/ARCHITECTURE.md`, section 5 ("Where is X coded"). Each folder in `features/` has its own README.
Design: `docs/GAME_DESIGN.md`. Plan: `docs/MILESTONE_1.md`. Why we chose things: `docs/DECISIONS.md`. Bugs we've fixed: `docs/BUGS.md`.
Rules for AI assistants working on the code: `CLAUDE.md`.
