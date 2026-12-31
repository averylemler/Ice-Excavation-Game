# Bearville: long-term growth plan

**Status: the tall buildings and the stadium of section 2 are built (2026-12-26, from Blue Ice to Primordial Ice, no permafrost; see `docs/DECISIONS.md`). The rest is a plan only, and Avery has not approved it.** Avery (2026-12-09): "I'm open to the town being larger. Maybe eventually, once they're able to start building with the permafrost or with the lower levels of ice, they can start building large almost skyscraper buildings, or a stadium or something large like that."

Today Bearville is one town of 23 buildings (fire pit, homes, town square, ice tower, lodge, great hall) that grows with the litres of ice sold, each building made of the deepest ice sold for it. The "Add caves, cold and co-op" thread is slowing the pace and making later buildings wait for deeper ice (`buildings_per_layer`). This plan builds on that and on expeditions (Bearville carries over from one expedition to the next).

## 1. The idea in one line

The town grows **outward in districts, one per expedition**, and **upward with the ice it is built from**: soft surface ice gives igloos and houses, hard deep ice gives multi-storey buildings, and the deepest ice plus permafrost gives skyscrapers and a stadium.

## 2. What unlocks bigger buildings

| Building material (deepest ice sold so far) | New kinds of building | Size |
|---|---|---|
| Snowpack, Firn | igloos, big igloos, fire pit | 1 storey (today) |
| Glacier Ice, Blue Ice | ice houses, ice tower, lodge, great hall | 1 to 3 storeys (today) |
| Ancient Blue Ice | ice apartments, market hall, bear school, ice bridge | 3 to 5 storeys |
| Black Ice | clock tower, bathhouse with steam, harbour cranes | 5 to 10 storeys |
| Primordial Ice | **ice skyscrapers** (20 to 40 m), aurora observatory | 10+ storeys |
| **Permafrost** (new: frozen ground under the ice or in the caves, when that lands) | **ice stadium** (bears play ice hockey or curling), monorail, skyline landmark per site | landmark |

Permafrost can be a new sellable material from the cave thread's caves or from below the chamber. The bear pays little for it, but only permafrost can be used for the biggest landmarks, so it gives a reason to dig it.

## 3. Districts, one per expedition

- **Expedition 1: Old Town.** The town we have now (square, rings of homes, tower, lodge, great hall).
- **Expedition 2: Harbour.** Next to Old Town, along a frozen river: apartments, market hall, cranes, ice bridge.
- **Expedition 3: Midtown.** Taller buildings around a second plaza: clock tower, school, bathhouse.
- **Expedition 4: Skyline.** Skyscrapers in a grid, the observatory.
- **Expedition 5+: Stadium district.** The stadium and a landmark for each site visited.

A district opens when the expedition starts and fills as ice is sold, like today. Old districts stay, so the town shows the whole history of the game: igloos made of white snow in the middle, violet primordial skyscrapers on the edge.

**Where is the town at a new site?** Default: the bears follow the team and the whole town stands past the rim at every new site, in the same place relative to camp (that is how it works today, it costs nothing extra). Alternative for Avery: the town stays at the first site and a sign or zipline shows the way.

## 4. Making it fun, not only bigger

- **More bears move in** with each district (families, shopkeepers, hockey players in the stadium). A population count on the stand.
- **Town perks** (small, so they don't replace upgrades): the market hall raises the ice price a little, the observatory adds scanner range, the stadium holds a "big game" event that pays a bonus once per expedition.
- **A view from the deck:** tall buildings make the skyline visible from the pit, a reward you see while digging.

## 5. Technical plan (for later threads)

- `VillageConfig.plan` becomes a list of districts, each with its own plan and layout (`VillageLayout` per district, placed around the first one so districts never overlap the pit or the museum).
- Building shapes stay lists of ice blocks drawn with one MultiMesh per building. Skyscrapers use bigger blocks so a 40 m tower is still a few hundred blocks. Far districts get a cheap stand-in mesh (LOD) so a large town keeps the frame rate.
- Save: buildings already store the ice layer they are made of; add the district index. Old saves: everything is Old Town.
- Each new kind of building needs a test like `test_town_plan_and_pace` (no overlaps, a bear path to every plot) and a screenshot in `tools/village_shots.gd`.
- Pace: litres sold (today) + the deeper-ice cap (caves thread) + the expedition number (opens districts).

## 6. Questions for Avery

1. Should the bears follow the team to every new site (default), or stay at the first site?
2. Which landmark matters most to build first: skyscrapers or the stadium?
3. Should town perks exist, or should the town be only for looks?
