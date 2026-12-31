# Village

The polar bear who buys your ice, and Bearville, the small town it builds with it (Avery's idea). Section 6.19.

The sell crate is gone: you sell at the **polar bear's stand** at the pit's edge, to the right of Bearville as you face it from the pit (Avery), where belts can reach it (press E). The bear pays more per litre for deeper, harder ice (the layer's `value_multiplier` in `data/pit/pit_config.tres`; the stand's price board lists every layer reached so far). Every litre of ice sold, at the stand or by the bucket lift, counts toward the next building, so the town grows with how much ice you dig. Each building goes up bit by bit: every time the bear has another 750 lbs of ice stored toward it (every few sales, `trip_lbs`), the bear leaves a "Gone building" card, walks round the rim to **Bearville**, builds that stage block by block, and walks back. The town: a fire pit and a paved town square in the middle, homes (igloos, big igloos, ice houses) in two rings around it, an ice tower, a lodge and a great hall, and from Blue Ice down tall buildings round and behind them, each layer higher than the last: townhouses, apartments, a clock tower, high rises, three skyscrapers and a stadium that finishes the town, 41 buildings in all. Each layer's ice has its own colour (white snowpack down to glowing violet primordial ice), and a building is made of the deepest ice sold for it, so you can see the village change as you dig deeper. A bear family moves in next to every 3rd home.

| File | Job |
|---|---|
| `village_service.gd` | Host-owned state: buildings (the ice layer each is made of), litres of ice toward the next one, deepest ice ever bought. Counts `EconomyService.ice_sold`; saved as section `village`, sent to joining players; kept across pits and expeditions |
| `village_config.gd` (+ `data/village/village_config.tres`) | Building pace (first cost, growth), build order, ice colours per layer, where the village, town pole and stand are, bear speed |
| `village_layout.gd` | Math: the town square past the rim (read from the pit's config, so it follows the pit size), special building spots, rings of homes, tall buildings (`tall_spots`), the street, the town pole, the stand at the pit's edge, the lanes the bear walks |
| `village_buildings.gd` | The catalogue: ids, sizes, and `parts(kind)`, everything a building is made of, bottom to top |
| `village_parts.gd` | Lists of ice blocks, timber, snow, windows, icicles, lanterns and chimneys, and how to lay the common things (window, door, pitched roof, chimney, drifts) |
| `village_homes.gd`, `village_landmarks.gd` | Shapes of the igloos, ice house and lodge; and of the fire pit, town square, ice tower and great hall |
| `village_tall.gd`, `village_storeys.gd` | Shapes of the tall buildings and the stadium, and the storeys, windows and roofs they are stacked from |
| `village_fittings.gd` | The clock (shows the game's time), skyscraper beacons, the stadium's hockey players, fans and floodlights, and the solid shapes of the tall buildings |
| `village_night.gd` | Lights the windows after dark and sets the clock |
| `village_building.gd` | One building: a layer per material, its lights and fittings, a solid shape, maybe a bear family |
| `village_layer.gd`, `village_block_mesh.gd` | One material of a building drawn in one go (MultiMesh): rounded blocks up close, plain ones from 26 m and for shadows |
| `village_lights.gd` | Lanterns by the doors after dark, chimney smoke, the fire in the fire pit |
| `look/*.gdshader` | Looks: ice with depth, cracks and frost (igloos glow from inside at night), timber, snow, windows with rooms behind them, flames. `block_shape.gdshaderinc` rounds every block. Pictures in `assets/village/surfaces/`, made by `tools/village_textures.py` |
| `village_view.gd` | Shows the village (the next building partly built), the town pole and sign; sends the bear whenever another 750 lbs is stored but not built |
| `village_lamps.gd`, `village_decor.gd` | Lampposts (Town Street Lamps: 5 at first, one more per 3 buildings; `VillageLamps` picks spots clear of doors, paths, walls and props) and posters (Recruiting Posters: lodge wall, both sides of every 3rd lamppost, the town pole until there is either) |
| `bear_trip.gd` | One trip: stand -> round the rim -> plot -> build up to what's paid for -> back |
| `polar_bear.gd` | The bear's model, poses and smooth turning (also the families and the hired bears) |
| `bear_gait.gd` | Pure math: where a bear's feet are, from the ground it covers, so they never slide |
| `bear_skin.gd` | The bones every bear shares, its body and its clothes (`wear()`: scarf; trader's apron; crew's hard hat and vest; artist's beret, smock and chisel). The meshes in `assets/village/bear/` come from `tools/bear_rig/build_bear_looks.gd` |
| `bear_fur.gd`, `bear_fur.gdshader` | Real fur: thin layers of hair over the skin, combed, flat under clothes; fewer layers far away and on lower graphics levels |
| `bear_life.gd` | Pure numbers: breathing, blinking, looking around or at a player close by, ear flicks, shifting weight |
| `bear_look.gd` (+ `data/village/bear_look.tres`) | Fur length and layers, distances, fur and scarf colours |
| `bear_skin.gdshader`, `bear_cloth.gdshader` | The skin under the fur (all there is far away), and the cloth, tape and paint of the clothes |
| `bear_stand_view.gd` | The stand's looks: counter, awning, price board, progress line, "Gone building" card |
| `village_site.gd` | Puts it all in the level and registers the debug panel and cheats |
| `village_cheats.gd` | `village_sell <litres> [layer]`, `village_build [count] [layer]`, `village_finish`, `village_clear`, `village_visit` |

**Flow:** E on the stand -> `EconomyService.request_sell()` -> host `_apply_sell()` pays and emits `ice_sold(dollars, litres, best_rate)` (`best_rate` = value per litre of the best chip in the pack, from `InventoryService.get_best_rate`) -> `VillageService._apply_sale()` -> enough sold? `_apply_build(layer)` -> `_on_building_applied()` on every PC -> `building_added` -> `VillageView` plays the trip.

**Debug:** F3 "Village" panel (buildings, next cost, best ice, where the bear is). Screenshots: `tools/village_shots.gd`. Tests: `tests/village/test_village.gd`.
