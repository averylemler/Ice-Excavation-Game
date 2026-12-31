# Model lab

Dev tools to look at any model and prove what a change did, without playing the game. Nothing here ships in the game or changes game state.

| I want to | Run |
|---|---|
| Look at every find, bear, machine, tool, prop and building in a web page | `tools/model_lab/make_viewer.sh /tmp/viewer`, then `python3 -m http.server -d /tmp/viewer` and open http://localhost:8000 |
| See what a change did to the models, side by side | `tools/model_lab/before_after.sh origin/main /tmp/proof` |
| Prove a speed-up or shader change looks exactly the same | `tools/model_lab/before_after.sh origin/main /tmp/proof --all` |
| Check that the bears' paws don't slide | `godot --path . --fixed-fps 240 -s res://tools/model_lab/lab.gd -- steps /tmp/steps` (add `--strict` to fail when one slides) |

Set `GODOT=/path/to/godot` if `godot` is not on the path. Everything but `steps` draws, so it needs a display; the shell scripts use `xvfb-run` when there is none.

## How it works

- `model_catalog.gd` lists the models and builds each one with the game's own code. Finds, tools, props and Bearville buildings are read from the game's data, so new ones show up by themselves. **A new machine, animal or camp scene needs a line there.**
- `model_bake.gd` counts triangles, makes a fingerprint (changes only when the shape or colours change) and writes `.glb` files. The bumpy noise on placeholder finds is a Godot effect a web page can't show; the in-game pictures under each model do.
- `look_bake.gd` turns models built by `MeshForge` into plain materials for the web page (chipped paint, wood grain and snow only show in the game and its pictures).
- The bears' layers of fur need their shader, so the web viewer shows the skin underneath; the pictures show the fur.
- `moving_bake.gd` films the bears in each pose for the viewer.
- `lab_stage.gd` is the photo studio: the sky, sun, fog and picture effects of the pit level (`DayNightLook`), on snow.
- `before_after.sh` checks the old version out into a temporary folder, compares fingerprints, photographs only the models that differ from the same spot in both, and writes `report.md`, `report.json` and one picture per model. It works back to 2026-12-15 (day and night). Worker bears show as "not there" before `WorkerOutfit` existed.
- `footfalls.gd` is the paw-step math: a paw within 1 cm of the ground is down; how far its lowest point moves while down is the slide. Up to 10 mm is good, up to 50 mm so-so, more is sliding.
- `viewer/index.html` is the web page. It gets three.js from cdn.jsdelivr.net.

Tests: `tests/model_lab/test_model_lab.gd`.
