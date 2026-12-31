# Environments

The look of the five environments (Avery's story: blue, green, amber, red, pink): land and sky around the pit, Bearville's extras under each town's own name, the lost city below the ice, and which 25 finds belong where. Section 6.35.

**Not in play yet.** These are the art and the data only. Nothing in the pit level loads them, and the 84 new finds and the Ember Dragon wait in `data/environments/finds/` (everything in `data/specimens/` is in the game at once).

| Environment | Site | Town | Lost city | Lost bear |
|---|---|---|---|---|
| `blue` | Frostmere Basin | Bearville | Tidehold | Halden |
| `green` | Aurora Pines | Bearwood | Mosswick | Fern |
| `amber` | Amber Dunes | Bear Mesa | Sunspire | Sol |
| `red` | Ember Ridge | Bearcano | Emberhall | Cinder |
| `pink` | Blossom Vale | Bearbloom | Rosehaven | Queen Rosalind |

| File | Job |
|---|---|
| `environment_look.gd` (+ `data/environments/looks/*.tres`) | Names, ice layer names and colours, sky, fog, sun, lost bear, the 25 finds, and the three layouts |
| `environment_layout.gd` (+ `data/environments/layouts/*.tres`) | Which piece stands where: land, town extras, lost city |
| `environment_materials.gd` | Colours the named surfaces (ICE, ROOF, TIMBER, GOLD, CLOTH ...) of a piece, so one shape serves all five |
| `environment_set.gd` | Builds a layout, plus the ground |
| `environment_sky.gd`, `aurora.gdshader` | Sky, sun, cavern air, northern lights |
| `ground.gdshader` | Snow, sand, ash or petals, laid so the picture's repeat does not show |

**Lost cities:** five different places, each with its own ground, plan and landmark (section 6.35). Build one with `is_lit = false` for the dark, abandoned city the player finds; `set_lit(true)` lights it.

**Art:** `assets/environments/scenery/` (land and trees), `kit/` (city buildings, signs, props), `bears/` (the lost bears, and three townsfolk, `folk_1..3`, that no city uses until the Hearthstar ending is built), `textures/` (repeating surfaces); finds in `assets/specimens/<find>/`. All of it was made with scripts in Blender and no new Tripo credits; the lost bears and the Ember Dragon reshape Tripo models the game already had (`docs/CREDITS.md`).

**Pictures:** in `docs/screenshots/environments/` (`cities_before_after.jpg` has the first cities on the left). New ones: `godot --path . --fixed-fps 60 -s res://tools/environment_shots.gd -- /tmp/shots [blue,green,...] [land,town,city,finds]`.
**Tests:** `tests/environments/test_environments.gd`.

**To put it in play later:** move a find's `.tres` to `data/specimens/`; give the pit the look's layer names and colours; build `look.scenery` around the rim instead of `Mountains`; the city needs collision (it has none now) and somewhere to stand under the chamber. The Hearthstar pieces come from the museum's `HearthstarModel` and float over `kit/star_stand` (1.9 m up).
