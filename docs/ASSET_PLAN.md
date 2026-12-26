# Asset plan: where bought art would help most

Code can make the ice, lighting, snow and effects look good. It can't make a fox look like a real fox: that needs a 3D model made by an artist. This is where buying asset packs (or hiring an artist) would help most, in order. **Bone, fish and fox now use Tripo AI models (see `docs/CREDITS.md`); nothing has been bought.** Prices are rough ranges from the big stores (Fab, CGTrader, Unity Asset Store, Superhive); check each one before buying.

## Before buying anything: licence check
- The licence must allow use in **any engine** (we use Godot) and in a **commercial game**. Fab's Standard License is meant to work outside Unreal, but some listings are Unreal-only content; Unity Asset Store items are licensed for use outside Unity too, but read each page.
- Prefer **glTF (.glb) or FBX** files. Godot imports both. Avoid packs that only ship `.uasset` or `.unitypackage` files with Unity-only shaders.
- Keep a list of every bought asset, its licence and its link in `docs/CREDITS.md` (AI-generated models are listed there too).

## Priority list

| # | What | Why it matters | Rough cost | How it plugs in |
|---|---|---|---|---|
| 1 | **The finds** (animals first: fox, penguins, sabre-tooth cat, mammoth, fish) | They are the reward you look at most. Primitive shapes read as toys. | Single realistic animal $15-60 each; animal packs $40-150 | Replace the scene in `features/specimen/placeholder/<find>.tscn`; the ice shape is built from the model's collision shapes, so add simple capsules/boxes that match the model (see `features/specimen/README.md`) |
| 2 | **Hand tools** (toothpick, spoon, chisel, pick, pickaxe) | Always on screen in first person | Tool/prop packs $10-40 | Give `ToolView` a scene per tool instead of `ToolModels.build()` (one small code change, planned) |
| 3 | **Camp props** (tent, crates, shop table, generator, flags) | Makes the dig site feel like a real expedition | Arctic/camp prop packs $20-60 | Swap `levels/props/*.tscn` |
| 4 | **Artifacts and space finds** (treasure chest, satellite, longship, UFO) | Later levels, bigger set pieces | $20-80 each, sci-fi kits $30-100 | Same as #1 |
| 5 | **Sounds** | Done with free CC0 and CC BY sounds and computed ones (2026-12-26, see CREDITS.md). Recorded bear voices would be the first thing worth buying | SFX packs $15-50 | Swap files in `assets/audio/`, numbers in `data/audio/sounds/` |
| 6 | **Snow/rock/ice textures** (PBR) | Ground and mountains | Many free (CC0, e.g. ambientCG, Poly Haven); paid $10-30 | Materials in `levels/pit_site.tscn` and `features/pit/pit_surroundings.gd` |

**A sensible first purchase:** one realistic arctic animal pack plus a camp/props pack, about **$60-200** total. That covers the first 4 levels and the camp, which is everything a playtester sees in the first hour.

**Hiring an artist** instead: custom stylised-realistic animals typically cost a few hundred dollars each. Worth it later for a consistent look and for finds no pack has (leprechaun, cold-case items).

## Assets still needed (running list, Avery)

Everything below is a placeholder built from shapes today. Keep this list up to date when a placeholder is added or replaced.

| What | Placeholder now | Wanted | Plugs in at |
|---|---|---|---|
| **Bear worker outfits** (3 to 4) | Polar bear shapes with a coloured hard hat and vest (orange, yellow, blue, green) | 3 to 4 distinct outfits, e.g. miner (hard hat, headlamp, overalls), hauler (vest, gloves, back harness), conveyor operator (cap, apron, ear muffs), winter parka | `features/workers/worker_view.gd` (`OUTFITS`, `_make_bear`), bear body `features/village/polar_bear.gd` |
| **Bear artist** | The worker bear with a red beret and a smock | Its own look: beret, paint- and ice-dust-covered smock, chisel and mallet, maybe round glasses | `worker_view.gd` |
| **Bear animations** | The shape bear's simple poses (stand, walk in place, build) | Dig, carry, shovel into a hopper, operate a lever, idle | `polar_bear.gd` poses |
| **Ice Robot** | Yellow box on a drill with legs and a launcher barrel | Rugged drilling robot with a spinning drill head, braces against the bore wall, an ice cannon on top | `features/automation/automation_models.gd` `robot()` |
| **Robot tripod / charging console** | Yellow tripod with a beacon | Tripod and winch over the bore; later the charging console the robot returns to | `automation_models.gd` `tripod()` |
| **Hopper** | Blue funnel on legs | Big steel catcher with a chute and a fill gauge | `automation_models.gd` `hopper()` |
| **Conveyor belt** | Black belt, rails, legs, chevrons | Belt with rollers and a scrolling texture; corner pieces | `automation_models.gd` `belt()` |
| **Block Compactor** | Red box with a press plate | Hydraulic press that stamps out clear ice blocks | `automation_models.gd` `compactor()` |
| **Bear job board** | Blue board on two posts | Wooden Bearville notice board with paper job postings | `worker_view.gd` `_build_board()` |
| **Ice sculptures** (bear artist) | Six simple shapes in tinted clear ice: bear, penguin, castle, leaping fish, snowflake, swan | Real carved-ice models with bevels and an engraved plinth | `features/workers/sculpture_models.gd` |
| **Belt Splitter, Storage Silo, Sorter, Ice Polisher** | Coloured boxes, a tank with a gauge, a spinning polishing wheel | Machines that match the conveyor and compactor models | `features/automation/line_machine_models.gd` |
| **Bear voices and motors** | Computed, not recorded | Real bear grunts and huffs, real drill and chainsaw recordings | `assets/audio/bears/`, `assets/audio/loops/` |

## Done in code so far (no purchase)
- Ice: thickness-based colour and darkness, bubbles, cracks, frosty fresh cuts (`features/ice/ice.gdshader`).
- Finds: bumpy, mottled surfaces on every placeholder part (`features/specimen/look/specimen_surface.gd`, numbers in `data/specimen_look.tres`).
- Tools: a separate model for each of the 9 tools (`features/tools/tool_models.gd`).
- Scene: snow ground, mountains, camp, falling snow, warm heater light, SSAO, glow.
