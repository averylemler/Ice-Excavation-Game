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
| 5 | **Sounds** (ice cracks, chips, tool hits, wind) | Audio sells "realism" as much as visuals | SFX packs $15-50 | Planned audio pass |
| 6 | **Snow/rock/ice textures** (PBR) | Ground and mountains | Many free (CC0, e.g. ambientCG, Poly Haven); paid $10-30 | Materials in `levels/pit_site.tscn` and `features/pit/pit_surroundings.gd` |

**A sensible first purchase:** one realistic arctic animal pack plus a camp/props pack, about **$60-200** total. That covers the first 4 levels and the camp, which is everything a playtester sees in the first hour.

**Hiring an artist** instead: custom stylised-realistic animals typically cost a few hundred dollars each. Worth it later for a consistent look and for finds no pack has (leprechaun, cold-case items).

## Done in code so far (no purchase)
- Ice: thickness-based colour and darkness, bubbles, cracks, frosty fresh cuts (`features/ice/ice.gdshader`).
- Finds: bumpy, mottled surfaces on every placeholder part (`features/specimen/look/specimen_surface.gd`, numbers in `data/specimen_look.tres`).
- Tools: a separate model for each of the 9 tools (`features/tools/tool_models.gd`).
- Scene: snow ground, mountains, camp, falling snow, warm heater light, SSAO, glow.
