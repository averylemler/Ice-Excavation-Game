# Decisions log

One entry per technical or design decision: what, why, alternatives considered. Newest first.

## 2026-12-31: Combining PRs 68 to 77 (Avery: "all finished work that has not been merged yet should be merged")
- **Stadium bears:** the hockey players and fans (PR 73) were built from the old ball-and-box bear, which PR 76 removed. They now use the realistic body. A player's stick follows its paw and slides over the ice (`PolarBear.paw()`). The fans are one bear baked without bones or fur (`BearSkin.still()`), with lighter versions for further away, because nine bears with fur would be up to 750,000 triangles.
- **Renumbered:** the builder bear's path bug is B-073 (two branches used B-062); Audio is section 6.38 and Crash reports 6.39 of ARCHITECTURE.

## 2026-12-31: Life-size giants, a small chamber, and five different lost cities (Avery)
- **Ask (Avery):** giants must be life-size and fit the museum, so no cathedral or Atlantis; the chamber gets smaller and the lost city is the finale; the lost cities must not be "all the same just different colors", and look abandoned until the Hearthstar is lit.
- **Giants:** tugboat 15 m, Spinosaurus 14 m, locomotive with tender 12 m, jade dragon 12 m, and a statue of Mosswick's tree 8 m tall like the tallest of the others. The model is the real size, so `final_find_scale` is gone.
- **Chamber is a bowl:** its top has to be as wide as the pit's bottom rim, or you could dig out past its wall. So the sides slope in to a floor of 8 to 13 m radius instead of a flat floor as wide as the rim (31 m or more on the standard pit).
- **Old saves:** a new giant names the old one it `replaces`; a claimed ocean liner counts as the tugboat, and a pit in progress gets the new giant.
- **The cathedral's Tripo model stays in the project** but is not used, because it cost credits.
- **No townsfolk in the dark cities (Avery, same day):** bears frozen in the ice around the city were tried and taken out, because they distract from digging out the lost bear. The townsfolk return when the Hearthstar is lit; their three models are kept for that.
- **One switch for a city's lights:** the same set is dark or lit, so the ending does not need a second copy of each city. The old city pieces nobody uses were removed.

## 2026-12-31: Giant finds are life-size in the museum (Avery)
- **Ask (Avery):** "I want them to be life-size [...] It needs to be items that are large but can fit in the museum".
- **Real size comes from the model,** not from a number someone has to fill in. Anything up to 16 x 11 x 8.5 m is shown as it is; the old city-sized giants are still shrunk to 5 m until they are replaced.
- **Along the walls, broad side to the middle.** The planned five are 7 to 15 m long. Two rows on long low stands leave a wide aisle to look at them from; the deepest one (the tree statue) stands in the round end, seen through the arch.
- **The hall is as long as the giants need.** `GiantRows` tries every way to share them over the two walls, then moves each stand along the real curve until there are 1.6 m to walk round it. With the planned five the straight part of the hall grows from 18 m to 32 to 36 m, depending on the pit.
- **A shown giant is solid,** so you walk round it, not through it.
- **Rejected:** one row down the middle (twice the length), and a wider hall (it would push the building off the rim).

## 2026-12-31: The museum curves round the pit and changes colour (Avery)
- **Ask (Avery):** "Make it more organically shaped around the pit, so it curves around the edge of the pit. The museum should change color based on the different environments".
- **A crescent with the door in the middle.** You walk in under the chandelier; finds are in a wing to each side and the giant finds hall is past the left one. The ends are round, with half domes. A door at one end would have made one very long walk.
- **The curve is the rim's own outline, softened,** so each size of pit gives another shape. Where the rim wobbles, the wings move out until they are `wall_past_rim` from the edge.
- **Planned straight, then bent.** Layout, walls and windows keep their simple straight maths; one class (`HallBend`) moves every point onto the curve, and long faces are cut into pieces of at most 1.5 m. Stands on the pit side are spaced wider in the plan, because the inside of a curve is shorter.
- **What players bump into is wedges cut to the curve,** not turned boxes, so floors have no steps or gaps.
- **Colour is shader values, not other models:** the mesh says which kind of ice each part is, and a `MuseumTint` per expedition gives the kinds their colours (blue, green, amber, red, pink, then again). It goes by expedition number, so it stays right when the draft environments replace today's sites.
- **Room for all finds (Avery: 25 in each of five environments):** checked with the planned sizes, 57 small, 37 medium, 31 large and 5 giants. The main hall grows from 47 x 20 m to 65 x 25 m by itself as finds are added; `max_hall_length` went from 40 to 80 m so it grows along the pit instead of getting too wide for its vault.
- **The Hearthstar stands across from the front door,** under the chandelier, so it is the first thing you see. Which pieces are found is its own small service, not part of the collection, because pieces are not finds: they have no price, condition or stand of their own.
- **Cost:** the museum covers about a third of the snow round the rim. A yard machine that already stands there in a saved game ends up inside it.

## 2026-12-30: Environment art is made by scripts, and waits outside the game (Avery)
- **Ask (Avery):** make the 84 new finds as realistic as possible without Tripo credits, plus the land, the towns (each with its own name) and the lost cities.
- **Decision:** the models are sculpted by Python scripts in Blender. Finds and land are baked to one light mesh with colour, normal and roughness pictures, like the Tripo finds. Buildings and signs are not baked: their surfaces are named (ICE, ROOF, TIMBER ...) and share repeating textures, so one building can be blue, green, amber, red or pink and stays sharp up close.
- **Pictures beside the model:** new `.glb` files point to their pictures instead of also holding them, so each picture is stored once (the Tripo ones are stored twice).
- **Not in play:** `data/specimens/` puts a find in the game at once, so new definitions sit in `data/environments/finds/` until Avery says to add them.
- **Ember Dragon:** the Frost Dragon's model with new colours, since the volcano pit has it instead.

## 2026-12-26: Realistic Bearville buildings without bought or generated models (Avery)
- **Decision:** every building stays a list of parts, now sorted by material (ice, timber, snow, windows, icicles). One block mesh is stretched to every size and a shader keeps its rounded edges the same width, so buildings still go up block by block and take the colour of the ice you sold. No Tripo credits used.
- **Looks:** the pictures of ice, wood and snow are made by `tools/village_textures.py`. Clouds and cracks in the ice slide behind the surface as you move, windows show a room behind the glass, igloo walls glow from the lamp inside at night.
- **Speed:** a building is at most one draw per material. Rounded blocks are drawn only within 26 m, and shadows always use plain blocks. Lanterns cast no shadows and fade out with distance.
- **Rejected:** see-through ice (slow to draw, and sorts badly with hundreds of blocks); one finished model per building (couldn't be built bit by bit or change colour).

## 2026-12-26: Bearville grows upward with deeper ice (Avery)
- **Ask (Avery):** "once they're able to start building with the permafrost or with the lower levels of ice, they can start building large almost skyscraper buildings, or a stadium". Item 5 of the seven Avery picked on December 25.
- **Decision:** the third ring of homes became tall buildings, and every layer builds higher than the one above: 3 storeys in Blue Ice, 5 storeys and a clock tower in Ancient Blue Ice, 8 storeys in Black Ice, three skyscrapers (37 to 50 m) and the stadium in Primordial Ice. The stadium finishes the town instead of the great hall, which moved up to Ancient Blue Ice.
- **Pace unchanged:** still 41 buildings with the same costs and the same share per layer, because a pit was just rebalanced to 15 to 20 hours and the scorecard has the town finish at 90 to 95 % of a pit. Only what stands on the plots changed.
- **Where:** low ones at the sides, the highest behind the town, the stadium to the left. The skyline shows from the camp and from inside the pit, and hides nothing.
- **Old saves:** a save stores only the ice of each building in order, so a town past its 18th building shows the new ones on their new spots. The first 18 stay the same and where they are.
- **Bears walk lanes:** the bear used to cut through the second ring of homes to reach the third. It now follows lanes between the rings.
- **Looks:** blocks and windows are one draw each per building, fans in the stadium are one mesh. In the speed test's Bearville the finished town draws about 11 % more triangles. No Tripo credits.
- **Left out** (from `BEARVILLE_GROWTH.md`, not approved): permafrost, town perks, a district per expedition.

## 2026-12-26: Realistic bears from the model we already have (Avery)
- **Ask (Avery):** bears as realistic as possible without Tripo credits.
- **Decision:** the trader's Tripo model has a whole bear under its scarf and apron. `tools/bear_rig/build_bear_looks.gd` takes the clothes off, smooths the painted-on fur away and saves one body that the trader, the workers, the artist and the Bearville families share. The bear made of balls and boxes is gone. Clothes are laid round the body by the same tool.
- **Fur:** 16 thin layers of hair up to 9 m away, 6 to 28 m, none further (`data/village/bear_look.tres`). High graphics uses all of them, Medium about half, Low none. One mesh and one draw call per bear.
- **Movement:** knees, chest, head, ears and eyelids got bones, and `BearLife` decides when a bear blinks or looks around. The paws still follow `BearGait`, so they don't slide.
- **Cost:** about 225,000 thin triangles for a bear close by on High (84,000 further away), and 0.03 ms of processor time per bear. Not measured on a real graphics card yet; if a crowd of bears is slow, lower `near_layers` or `near_metres`.
- **Rejected:** new Tripo models (credits), hair cards (hand work, and they show their edges), painting better fur on the old picture (stays flat).

## 2026-12-26: Ice sounds are recorded ice with a pick on stone (Avery)
- **Avery:** the first version sounded "like glass" and "too fragmented", "like pieces of plastic hitting each other". The second, a computed dry knock, sounded "like wood". From four versions Avery picked D, "rock-hard ice".
- **Now:** real ice breaking, mixed with a pick on stone and a soft low thump under heavy blows. Glass: ringing recordings. Plastic: dozens of separate tiny ticks. Wood: a short tone between 200 and 900 Hz. Keep all three out of ice sounds.
- **Cost:** four recordings are CC BY 3.0, which needs a credit in the game, so the title screen has Credits.
- **Kept from the second version (Avery likes them):** ice landing in the Hopper (three heavy lumps, at the moments the three you see land) and the Ice Robot.
- **Sunrise and nightfall (Avery: "much more subtle and short"):** one quiet, round note each, 0.9 s, instead of the 3.1 s and 2.2 s stings. Avery: "good now".

## 2026-12-26: Sound (Avery)
- **Ask (Avery):** add sound first of the seven pieces of work; free sound effects are fine.
- **Only CC0 sources** (public domain, no credit needed, commercial use allowed), plus sounds computed by our own script. CC-BY and CC-BY-SA files were left out, so nothing about sound has to be tracked in a shipped credits screen. (Changed later that day for ice: see the entry above.)
- **Listeners, not calls in gameplay code:** features emit the signals they already had, and `features/audio` turns them into sound. Sound can't break digging or selling, and each PC plays its own without network messages.
- **`Sfx` is a static class, not an autoload,** and makes a player per sound with a limit per sound id. A pool wasn't needed: the limits keep it to a few dozen players at most.
- **A hit's pitch follows the tool only partly** (`tool_pitch_strength`), because bigger tools already have their own heavier recordings.
- **Ice too hard for the tool** gives a quiet, thin "tink" so you hear that nothing came off.
- **The background never creaks:** creaks are the cave-in warning. Drips only.
- **Selling is only the money (Avery, 2026-12-30: "just have the selling sound be the money sound"):** the trader no longer growls over the cash register.
- **Steps are worked out from how far each player moved,** so friends are heard too, and running is faster without extra data.

## 2026-12-26: The trader's arms are cut out of its model by a tool (Avery, BUGS B-061)
- **Decision:** `tools/bear_rig/build_trader_rig.gd` turns the one-piece Tripo model into a mesh with paw, shoulder and elbow bones, saved beside the model. It runs once, and again only if the Tripo model changes.
- **Why:** the arms are grown onto the body, so bones alone would stretch the side of the bear like a wing. Cutting along the armpit gives real arms. The skin that comes off is an open shell, so it lies over a round tube of plain fur (`round_arm.gd`); without that it hung at the elbow as a flap. A twist bone spreads the turn of a raised forearm along the upper arm. Doing it ahead of time costs nothing when the game loads.
- **Cost:** about 11,500 more triangles and one more picture, for one bear. The Bearville families keep the original model.
- **Rejected:** a new Tripo model or rig (credits), and moving only the forearms (a wave would stay at belly height).

## 2026-12-26: Speed and cleanup round
- **Chips:** the brush's math is written out inside the cutting loop. A function call per point was most of a chip's cost in GDScript. A test compares the two, so they can't drift apart. Rejected: a C++ module (every computer would need a build of it) and cutting on a worker thread (the pack, damage and co-op need the result at once).
- **Tests run as separate games, several at once** (`tools/run_tests.sh`), each with its own save folder. Rejected: sharing one level between tests, because one test's digging would change the next one's result.
- **Big scripts are split by base class** (`PitStore` under `PitVolume`, `PitMeshes` under `PitTerrain`, `BucketLift` under `MachineService`), so callers, node paths and network messages stay the same.

## 2026-12-26: Windows version, backup saves and crash reports (Avery)
- **Ask (Avery):** get ready for Steam: a Windows version that runs without Godot, backup saves and crash logs.
- **Folder with an .exe and a .pck, not one file:** Steam ships folders anyway, and a game packed inside its .exe is more likely to trip antivirus programs (a common report, not something we measured). The zip also holds the licence texts that must come with the game (Godot, both fonts).
- **`export_presets.cfg` is in git now,** so everyone builds the same thing. It holds no passwords; those would go to `export_credentials.cfg`, which stays out of git.
- **`config/name` stays "Ice Excavation (working title: Frostbound)" for now:** Godot names the save folder after it, so changing it would hide every existing save. When the final title is picked, set `config/use_custom_user_dir` and copy the old folder over once at the first start.
- **No cheats or F3 in the Windows version:** they are left out of release builds on purpose. Test with cheats from the Godot editor.
- **Steam co-op is not in this build:** the GodotSteam plugin is not in the repository. LAN and Tailscale co-op are.
- **Backups:** a full copy each time instead of only what changed (simple, and a save is small). Minutes apart instead of every save, or all 5 would be from the last 10 minutes. Pits that a new pit replaced are kept apart, so playing on can't push them out.
- **Crash reports stay on the player's PC:** sending them somewhere needs a server and a privacy text. A folder button is enough while testing; Steam or a service such as Sentry can come later.

## 2026-12-26: Tools and machines are built in code from detailed parts (Avery)
- **Ask (Avery):** better-looking tools and machines, without spending Tripo credits.
- **Decision:** `MeshForge` (`core/look/`) builds each model from rounded boxes, turned shapes, bent tubes, cut plates and drill threads, all in one mesh. Every corner stores what it is made of, so one material draws paint, steel, wood, rubber and lamps together.
- **Why one mesh:** a machine used to be 5 to 20 separate shapes, each drawn on its own. Now it is one, plus the parts that move. More triangles, fewer things to draw.
- **Wear, grime and snow are in the shader,** not in pictures, so there are no texture files and they stay sharp up close. Numbers in `data/look/*.tres`. Moving parts have no snow.
- **Power and heat tools now point forward** and have a grip you could really hold. How each tool sits in the hand is in its `.tres` (`held_degrees`, `held_offset`). Reach, swing timing and chips are unchanged.
- **Sizes, collision boxes, belt heights and part names are unchanged,** so saved yards look the same but nicer. Machine colours are kept, so you can still tell them apart at a glance.
- **Rejected:** Tripo models (credits, and one solid piece each, so drills, presses and wheels couldn't move), and bought packs (cost, mixed styles).

## 2026-12-26: Guide for the first 30 minutes (Avery)
- **Ask (Avery):** a guided first dig led by the bear, a hint the first time each new thing shows up, and a next goal on screen.
- **Goals are measured, not remembered:** "sold ice", "owns the Spoon", "3 kinds of finds" are read from the services. Old saves start at the right goal, co-op needs no messages, and there is no save section to migrate.
- **No forced steps:** nothing is locked while the bear leads. A player who runs ahead skips the goals they have done.
- **The trader itself leads,** borrowed from its stand, so the player knows who buys the ice. Selling works while it is away.
- **It has its own simple path finder** over the surface. `WorkerPaths` searches tunnels and floors and costs up to 0.4 s on fresh ice, which a new player would feel.
- **Cards stack in the corner columns** (goal under the pit card, hints under the stats card), so they can't cover the warmth meter or each other. Each has its own switch in Settings.
- **The first evening jumps ahead of every other goal,** because a night without a jacket ends the game.
- **Most Small pits have no mound,** so the "Dig here" sign, which was missing there, now stands beside the nearest find in the top layer.
- **Rejected:** a separate tutorial level (more to build, and players skip it).

## 2026-12-26: The museum is a hall of ice (Avery)
- **Ask (Avery):** "european architecture with arched windows and high ceilings, with a chandelier in the middle, but all made out of ice". What the museum holds and does is unchanged; only its look and size are.
- **Built in code, bay by bay,** because the hall grows with the collection, which a bought or Tripo building can't. No credits spent. A main hall 12 m high and a giant finds hall 15.5 m high, one arched window per bay each side.
- **Its own simple ice shader** (`museum_ice.gdshader`) instead of the pit's: walls you can't see through, so no screen reads and no sorting trouble across a 60 m building. Only the window panes are see-through.
- **Drawn as a few merged meshes.** Ribs, cornices and pilasters cast no shadows, which saves about a third of the shadow triangles. 15 lights without shadows.
- **Light follows the clock:** sun shafts swing with the sun by day; chandelier and wall lamps take over at night. The shafts are drawn shapes, not volumetric fog, so they work at every graphics setting.
- **Plaque text lies on the plaque** instead of turning to the player: the turning text slid off the plaque when seen from the side. Table labels still turn.
- **Rejected:** columns down the middle of the hall (they would stand between the exhibits, whose lanes move as the collection grows).

## 2026-12-25: Five gaps in prices and depths (Avery)
- **Ask (Avery):** fix the five gaps the game viewer found. One pit should take at most 15 to 20 hours, since players need several pits to collect everything.
- **Leprechaun $300,000 -> $15,000:** its pay dates from the single-block levels, where it was the ninth. It is buried in Firn and Glacier Ice, so it is now the best find of those layers but one (the treasure chest pays $20,000), a lucky dig that buys the next tool or two. It stays in both layers.
- **Storage Silo $10,000 -> $8,000,** like the Trading Chute beside it.
- **Grand Opening, Winter Festival and Penguin Tour Guide unlock at 18 m instead of 12 m.** Their prices ($100,000 to $150,000) stay, because lower prices would make a pit shorter. That also gives Ancient Blue Ice its milestone and something new to buy.
- **Mining Laser $4M -> $2M:** about 19 full packs after the Plasma Cutter's 11, instead of 38. Still the dearest upgrade.
- **Alternative for Ancient Blue Ice:** something new to build there, such as a robot heat drill or Blast Charges moved up from 25 m. Avery chose to keep the three upgrades.

## 2026-12-25: Game viewer page (Avery)
- **Ask (Avery):** a dev toolkit like the one in a post they shared; this part is one page to browse the tech tree, finds, prices and depths, and spot gaps.
- **Built by Godot from the real `.tres` files,** through the game's own classes (`TechTreeLayout`, `StatBlock`, `PitFindPlan`), so defaults and rules can't be copied wrongly. Nothing on the page is typed in by hand. It is a snapshot: build it again after a data change.
- **One HTML file with everything inside,** so it opens on a phone without the game. The built page is not committed, only its template.
- **"Priced like" a layer:** the deepest layer the digging tools cheaper than that price can cut. An upgrade is flagged when that is 2 or more layers from the layer that unlocks it.
- **"Full packs":** the pack with every cheaper pack upgrade, sold at the plain ice price. It leaves out finds, bears, robots and price upgrades, so it compares prices with each other and is not a play time. Play time is the balance scorecard's job.
- **Gaps are hints, so tests don't fail on them.** The thresholds are in `data/game_viewer/game_viewer_config.tres`.
- **Alternative:** a script outside Godot reading the `.tres` text. It would start faster, but it would miss values left at their defaults and need its own copy of the rules.

## 2026-12-25: Bears' feet follow the ground instead of a clock (Avery, BUGS B-060)
- **Decision:** the walk is worked out from how far the bear really moved each frame. A planted paw keeps its place in the world, then swings to where the body will need it. Slow bears stroll, fast ones jog (short hops), so one rule fits every speed.
- **Why:** a looping animation only fits one speed, and walking speeds are tuning numbers that change.
- **The trader:** its Tripo model is one piece without bones. No Tripo credits spent. The Bearville families never walk and stay without bones, which is cheaper to draw.
- **Rejected:** slowing the bears to fit the old animation (changes the game), and rigging the model at Tripo (costs credits, and a ready-made walk would still slide at other speeds).

## 2026-12-25: Model lab: a web viewer fed by the game's own code (Avery)
- **Decision:** models are built by the game's code, exported to `.glb` and shown in a web page, next to pictures taken by the game's renderer. Before and after pictures compare two versions of the game from the same spot.
- **Why:** a web page opens on any computer or phone without Godot, and covers Tripo files and models built in code the same way. The renderer pictures show the real light and materials, which a web page can only come close to.
- **Fingerprints first:** only models whose shape or colours differ are photographed, so a check of the whole game takes under two minutes. `--all` compares every picture pixel by pixel.
- **Paw steps:** measured from the live model at the speed the game moves it, not from the animation's formula, so it also works for models that get a real skeleton later.
- **Rejected:** a viewer inside Godot (needs the editor open), and listing models by hand (goes out of date).

## 2026-12-25: Deeper ice is harder to dig, and the Spoon matches the Toothpick (Avery)
- **Avery:** "deeper ice should be slower and more difficult to dig. Just make the speed of the spoon the same as the toothpick."
- **`PitLayer.hardness`** (`data/pit/pit_config.tres`): 1, 2.5, 6, 11, 16, 20, 22 from top to bottom. A chip holds 1/hardness of the ice, so it is smaller rather than the swing slower: hits stay snappy, a chip costs no more to compute, and a small chip near a find is safer. Saws cut that many times slower. Loose blocks aren't harder once they are free.
- **The numbers** were tuned with the balance scorecard so a relaxed player who frees every find needs about 15 to 20 hours, not over Avery's 20. A focused one needs about 8 to 10. The first hour stays the same.
- **Prices stay.** Harder ice already makes every later tool take longer to afford. Tripling later prices as well was tried: it mostly slowed the player who skips finds.
- **Bears and robots** slow down too: `hardness_exponent` 0.9 instead of 0.5 (at the bottom 25 times slower than in snow, was 6). Without it they earned 75 to 90 % of the money below Glacier Ice, so the game played itself; now it is about a third to a half for a focused robot player and less for bears.
- **Spoon:** 0.15 s a swing like the Toothpick (was 0.2). Both chips are as small as the ice grid shows, so they now dig exactly alike.

## 2026-12-25: One pit takes 15 to 20 hours at most (Avery)
- **Avery:** "15-20 hours maximum on one pit, considering players will need to play multiple pits in order to collect everything."
- **Replaces** the 20 to 25 hour target from 2026-12-08. Over 20 hours is now too long, so the scorecard only leaves a small warning margin above it (22 hours).
- **In the scorecard:** rule P2 is Avery's. The hours per layer in P1 were scaled to match and are still proposed.

## 2026-12-25: Balance scorecard with simulated players (Avery)
- **Ask (Avery):** tooling like the balance scorecard in a post Avery shared: write down how the game should feel, let simulated players with different styles play, and show pass, warn or fail per rule.
- **Decision:** `features/balance/` plays whole pits as numbers (5 styles, 8 pits, 2 paces) in about half a minute. Prices, tools, finds, bears and robots come from the game's own data files, and litres per chip are measured with the real `PitVolume.carve`. A new price or tool shows up without changing the scorecard.
- **Rules are data** (`data/balance/rules/`), each marked with where it comes from: Avery, a design doc, or `proposed` until Avery agrees.
- **Two paces:** how fast people play is a guess, so everything runs for a focused player and one who takes twice as long. What fails for both is the safer finding.
- **Alternative:** bots in the real level. Truer, but a 4 hour pit would take hours to run, so nobody would run it after each change.
- **No debug panel or cheats:** nothing of it exists while the game runs.
- **It reports only.** No balance number was changed.

## 2026-12-25: Speed test that is replayed on every version (Avery)
- **Avery:** "Using this as a guideline, build out something like this" (a post about picking target hardware and tracking how the game measures), and "Build out what you can without that information" about the computer's specs. So the target is a marked placeholder in `data/speed_test/speed_target.tres`.
- **Same steps, not same seconds:** places are driven by physics steps with fixed random numbers, so every version does the same digging and walking.
- **Work, not frame rate, on cloud computers:** they have no graphics card. What is timed is the game's own work per frame, which means the same with and without a window. Frame rates and graphics card times from a software renderer are not saved at all, so nobody can read them by mistake.
- **Lowest of the repeats:** other programs can only make a run slower, so the lowest is closest to the truth. A fixed sum (the yardstick) shows when the computer was busy.
- **One pit for all places** instead of a fresh one each: making a pit and its ice takes most of a minute on a cloud computer. The price is that new places must be added at the end.
- **The perf tests stay:** `tests/perf/` fail when something is far too slow; the speed test shows slow drift.

## 2026-12-22: What haulers fetch, bears on the bucket lift, builder bear pace (Avery)
- **Sources (Avery):** "Hauler bears should not take ice from robots directly. Robots can only shoot ice to a hopper. Hauler bears can take ice from digger bears or from compacter machines that aren't directly connected to a trade chute." Taken as the whole list, so haulers no longer empty hoppers either: a hopper needs a belt or a player. Sawn blocks on the floor stay (Avery asked for them on 2026-12-21). A compactor whose belt runs to the bear shop has nothing to fetch, like one with a chute. Players can still empty a robot's bin with E.
- **When a bear uses the lift:** only if the ice, the bucket and the whole way between them are at least `lift_min_depth` (2 m) down. Otherwise it would climb out of one hole to climb down another. So the lift helps where the dig under its rope is joined to where the diggers work. A hauler told to fill a hopper doesn't use it, since the lift sells what it brings up.
- **It stays down:** after tipping its load in, a hauler waits by the bucket and its next trip starts there. That is what saves the climbing.
- **Trips have two walks** (`out`, `home`) instead of one path walked both ways, because they no longer start and end in the same place. When the bear is at its drop-off one search still does for both.
- **Builder bear:** 750 lbs a trip, halfway between 1000 (too rarely) and 500 (too often).

## 2026-12-22: The player moves by "push out of the ice" near ice (BUGS B-052)
- **Ask (Avery):** fix the root cause of the lag close to any find, and anywhere similar spikes could arise.
- **Decision:** `IceMover` replaces `move_and_slide()` only while ice is within 0.1 m. Each step is at most 12 cm (the body's radius is 35 cm), then the body is pushed out of what it overlaps. If it can't fit, it stays where it was; it is never pushed through a surface.
- **Alternatives measured (one step beside the skull):** fewer slides per move (7 to 4.5 ms, still too slow); skipping most moves while blocked (halved the average, not the worst steps); Jolt physics (about half, and B-006 found players could pass through ice with it); spheres instead of a capsule (no steady gain). An overlap check costs about 0.04 ms, a sweep about 1 ms.
- **At most 3 physics steps per frame (was 8):** below 20 FPS the game now slows down a little instead of getting slower and slower trying to catch up.
- **Bears wait a moment before setting out:** their path search is spread over frames (`WorkerPathQueue`, 3 ms each), so a long walk takes a second or two to plan instead of freezing the game. A search keeps the columns as it first read them, so digging meanwhile can't mix them up.
- **Trade-off:** `is_on_floor()` and `is_on_wall()` only know about `move_and_slide()`, so other code must ask `PlayerController.is_on_ground()`.

## 2026-12-22: Cave-ins you can see coming; tips switch; Bearville lampposts and posters (Avery)
- **Ask (Avery):** more warning to put a beam up; see the ice cave in around you before it goes dark and the game-over screen shows; control tips can be turned off and must not cover the temperature warning; lampposts spread naturally and more of them as the bear builds; posters on the lodge or on lampposts, not on a board in front of an igloo.
- **12 s of warning** instead of 3: long enough to read the card, open the build menu and stand a beam. A beam ends the cave-in the moment it stands, not only when the time is up.
- **Caught is decided when the ice starts to fall,** not when it lands. The player is then held still (they can look around), so nobody dies after seeming to get away, and nobody misses the collapse.
- **The screen is black before the rubble fills in,** because a camera inside the ice sees out through it.
- **The countdown moved into a child node** (`CaveInCollapse`) and runs in `_process`, not on a timer: it stops when the game is paused, and a new pit cancels it.
- **Warmth meter and tips share one column** in the HUD corner instead of two fixed positions, so they can't overlap at any number of tips.
- **Lampposts come from a seeded search** that avoids doors, the bear's paths, walls and other props, with room kept for buildings not built yet, so they never move as the town grows. No real lights, as before: a dozen and a half lights would cost frame rate.

## 2026-12-22: Line machines and the bear artist (Avery)
- **Ask (Avery):** Storage Silo, Belt Splitter, Ice Polisher and Sorter; an artist bear, bought as a shop upgrade, instead of a Sculpture Press; sculptures need clear ice made from the lower levels, never the top ones. No generator, no Ice Elevator.
- **Clear ice starts at Blue Ice (12 m, the 4th of 7 layers):** Avery said "any of the lower levels". One number, `clear_min_layer`. The three top layers still polish and sell for more, but never turn clear.
- **Ice carries its layer:** hoppers, belts and compactors used to keep only litres and dollars. Loads are now `IceLoad` batches kept apart by layer. A batch gets its layer once, when it lands in a hopper: the deepest layer worth no more per litre than the batch (packs and robot bins only know litres and value). After that nothing is averaged, and a block pressed from mixed ice counts as its **shallowest** layer; that is what the Sorter is for. Known limit: a pack or bin that already mixes snow with very deep ice reads as a layer in between.
- **One service for four machines:** they all take a load, hold it and send it on. `LineMachineList` / `LineMachineService` hold the shared part and the few rules that differ.
- **Belts out are numbered by the order they were laid from the machine,** so the splitter and sorter need no ports to aim at. Belts laid either way round still join hoppers and compactors, but a belt out of a line machine must be started at it, and nothing else may use that belt to send ice back in.
- **Blocks go to the compactor's stock first, then ride out,** so a blocked line stacks blocks for a hauler instead of stopping the press at once.
- **Haulers leave these machines alone:** Avery's rule from the same day is that haulers only fetch from digger bears and compactors no belt empties. A silo or polisher with no belt out is emptied with E.
- **Artist:** one per team, from 33 m. 200 L of clear ice, 90 s, worth 2.5x that ice. The polisher holds 400 L back for it so belts can't sell it all first. Sculptures in Bearville earn nothing; they are for looks and stay in every later pit.
- **Alternatives:** clear ice by dollar value (wrong for mixed ice); separate services per machine (four copies of the same code).

## 2026-12-21: Everything is placed the same way (Avery)
- **Ask (Avery):** picking a build menu card should give a blueprint that follows the mouse, placed exactly where you click and then made out of ice from the pack; "this mechanic should be the same across all buildable items".
- **Everything is a BlueprintKind:** ladder, support beam, rope, ice compactor, robot, lamppost, hole cover, bridge and decor register one next to the hopper, chute and belts. A new buildable needs a kind and a card, nothing in the placer. The kind's `fit` turns "where you look" into a spot (the foot of a wall, over a hole, past an edge, from the deck) and its `model` is both the outline and the blueprint.
- **One placer:** `BlueprintPlacer` replaces `MachinePlacer`, `RappelPlacer`, `BeamPlacer` and `BuildingPlacer`; `AutomationPlacer` extends it with belts and the quick keys.
- **Cost:** what was free to place still costs no money, only a little ice (ladder 10 L, rope 8 L, beam 12 L, lamppost 15 L, cover 20 L, robot and compactor 30 L, bridge 60 L, decor 8 to 30 L), all under one starter pack. A little for ladders on purpose: you may need one to get out. Numbers are in each system's `data/*.tres`.
- **The instant `request_place_*` calls are gone,** so nothing (a co-op friend's game included) can build without the ice. Bears still stand their own ladders and beams.
- **Taking down is X** for covers and bridges: picking the card again while looking at one used to do it, which can't work when the card starts a blueprint.

## 2026-12-21: Hopper names, and a hopper picked per hauler (Avery)
- **Ask (Avery):** choose which hopper haulers go to; hoppers called "Hopper 1", "Hopper 2", ... in the order they were built; click a name to rename it.
- **The number is the hopper's id:** ids already count up in build order and are never reused in a pit, so only names players typed are stored (`HopperNames`). Saves from before names need no migration.
- **`hopper_id` instead of `to_hopper` on each bear:** 0 (`NO_HOPPER`) is the bear shop. In older saves "to the hopper" always meant the first one, so it loads as hopper 1. Changing a bear's job keeps the pick.
- **A full hopper:** the hauler's load is sold, as before, not tipped into another hopper, since the player picked this one.
- **Renaming in the world is a right-click** (like giving a bear a job): the mouse is captured while walking, so a sign can't be clicked. In the bear list the name is a normal button. Both open the same box.
- **The bear list is only rebuilt when something it shows changes:** every digger bite changes the bears, which would have closed an open drop-off list.
- This removes the first-hopper mirror (`HopperService.pos / yaw`) that the entry below left for later. `ConveyorService.compactor_*` is still there.

## 2026-12-21: Combining PRs 52 to 55; shared helpers so the next upgrade touches fewer files (Avery)
- **Ask (Avery):** before the upgrades go into main, check the code is healthy, not tangled, and easy to change and fix later.
- **Merge order:** 52 (bears), 54 (tools), 53 (tech tree, Building & Decor), 55 (conveyors). 55 changed the hopper and compactor into lists, so it goes last and the hauler code from 52 is carried onto the lists (a stopped digger or robot is still fetched first, from any hopper or compactor).
- **`GameSession.stat(id, base)` and `GameSession.owns(id)`:** "upgrades registered? then ask them, else the base value" was written out by hand 16 times for stats and 12 times for owned upgrades. Every service now calls the two helpers. They hold no state and no rules, so `GameSession` still only hands out services.
- **One list of menus in `levels/pit_site.gd`:** every screen that stops the player walking was named twice (its signal and its "is it open" check), and every PR that added a screen collided there. `_watch_menus()` has one line per screen.
- **`levels/pit_site_bucket.gd`:** the bucket lift's rope and floor moved out of `pit_site.gd`, which was over 300 lines after the merge.
- **Bridges for bears:** `PitSiteBuilding` called `WorkerPaths.set_walk_surfaces` through `has_method`/`call` because 52 was not merged when 53 was written. It is a normal typed call now.
- **Left for later (needs its own thread):** `HopperService.placed / pos / litres` and `ConveyorService.compactor_placed / compactor_pos` still mirror the first machine for the bears ("Ice to: Hopper" always means the first hopper). Replacing them with "the nearest hopper" would remove the second copy of that state.

## 2026-12-20: Late tools keep part of each chip (Avery)
- **Ask (Avery):** "once it gets to like the steel pickaxe and beyond ... each hit is too much ice, so then the pack is filling up really quickly ... maybe 10 hits for the power chisel to fill up my 2,200 pound backpack ... with the early tools in the beginning, it's nice to have it where it is now."
- **Decision:** each tool has a `pack_share`: the part of every chip's ice (and its value) that goes into the pack; the rest shatters into powder. Toothpick to Hand Saw stay at 1. Steel Pickaxe 0.8, Ice Auger 0.7, Power Chisel 0.6, Jackhammer 0.5, Thermal Drill 0.4, Plasma Cutter 0.3, Mining Laser 0.25. The power chisel now takes about 17 hits to fill that pack instead of 10.
- **Why not smaller chips:** Avery likes that the big tools dig fast to go where they want; only the pack filling was the problem. Chips stay the same size, so digging speed is unchanged.
- **Left alone:** saws (their blocks are deliberate and worth more), the Nano Scalpel (tiny chips), heat tools (a side branch; melt water is already worth only 20 %). All numbers are in `data/tools/*.tres`.
- **Trade-off:** money per hit drops for late tools by the same share; money per trip to the bear stays the same. Retune with `pack_share` if income feels slow.

## 2026-12-20: Tool rack: store, sell back or delete tools (Avery)
- **Ask (Avery):** "the ability for the player to edit their inventory and to remove tools. They can either delete the tool or put it in a chest for storage ... like a tool rack. Or they can sell it back to the shop. The tool shop, that is."
- **Decision:** a tool rack stands beside the tool shop table. E opens a screen listing every tool the team owns: hang it on the rack (off the hotbar) or take it back, sell it to the shop for 50 % of its price (`sell_back_ratio`), or delete it (asks once more). Selling or deleting gives the tool's unlock upgrade back, so the tool can be bought again in the tech tree at full price.
- **Team-wide:** tools are owned by the team (one upgrade list), so the rack is too: storing a tool takes it off every player's hotbar. Per-player hotbars would need players to have saved identities, which co-op doesn't have yet.
- **Guards:** starter tools can only be stored (they have no price and can't be bought again); the last digging tool on the hotbar (not a heat tool or saw) can't be stored, sold or deleted, so nobody is left unable to dig. Upgrades bought after a sold tool stay owned; upgrades that need it can't be bought until it is bought again.
- **Alternatives:** a chest you carry tools to (more walking for the same result); an inventory key that works anywhere (selling should happen at the shop, as Avery said; this can be added later for storing and deleting).

## 2026-12-20: Saw grid cuts pop every cell; freed blocks go straight into the pack (Avery)
- **Ask (Avery):** "anytime a block is cut out and is free ... that block automatically goes into your pack", and the grid pattern (outline, strips, lines across) should be the natural way to saw; "it's leaving a spot of ice". Agreed in the project chat: every closed cell pops out at the saw's full depth, leftover scraps are cleaned up, freed blocks go into the pack, and blocks that don't fit stay on the floor for E (or a hauler).
- **Decision:** (1) a cut's bottom is `saw_depth` below the median depth of the line as drawn (BUGS B-042), so every cut of one saw on one floor shares the same bottom and the cells come apart. (2) A line into the pit that ends within `end_snap` (15 cm) of an older groove or a hole is stretched to meet it. (3) Ice at most `sliver_cells` (2 cells, 12 cm) thick left between a cut and an older cut is swept into the pack with the crumbs (`PitSliverSweep`). (4) Every freed block that fits in the sawing player's pack goes straight in, smallest first, at the sawn block price. A block that doesn't fit stays on the floor and E puts it in the pack once there is room. The old 40 lbs carry limit is gone: the pack's room is the only limit, and a block bigger than a whole pack must be sawn smaller.
- **Why the median:** a hand-drawn line crosses older grooves; the few points that dip into them must not move the floor. The surface the player drew on is what most points sit on.
- **Hauler bears** now carry blocks left on the floor to the bear shop (PR 52, `IceBlockService.host_take_by_bear`).
- **Alternatives:** keeping the 20 L carry limit (Avery asked for every freed block to go into the pack); trying several floor depths per piece (slower, and still wrong when the line's own floor is off).

## 2026-12-20: Building and Decor, night pause, visible upgrades, 10+ upgrades per category (Avery)
- **Decision:** an 11th tech tree category, Building & Decor (paths Lights, Paths, Decor). One `BuildingService` owns every built piece (lamppost, hole cover, bridge, decor) as one synced list, because they share placing, taking down, saving and what a new pit keeps. Pieces are data (`data/building/building_config.tres`); a new decor kind is a prop plus a config entry plus its upgrade.
- **Night pause:** at night a machine only works if a light reaches it across the ground (camp lanterns 7 m, lampposts 9 m, x1.5 with Bright Bulbs, campfires 5 m). The rule is one function (`NightLight.works_at_night`) handed to `AutomationWork.set_rule`, so the automation code asks `AutomationWork.works(spot)` without knowing about lamps. Robot Floodlights let robots skip the rule. Operator bears only boost a compactor, so they pause with it. Agreed with the conveyor thread, which guards its hopper, belts and compactors with the same call.
- **Hole covers** rest at the highest ice under their edges and need a hole at least 0.8 m deep under the middle; open, the lid tips up and only the E prompt stays, so you can climb down. Removing one: pick Hole cover again while looking at it.
- **Bridges** go from the deck edge you face straight out until past the rim (+0.8 m). They are walkable for players at once; for bear haulers the level passes their walk boxes to `WorkerPaths.set_walk_surfaces`, which the bears thread adds (agreed between threads).
- **Visible upgrades:** a data list of looks (upgrade, anchor, prop, offset). It reacts to `stats_changed`, which fires on load and join, so upgrades bought before this change show their looks in old saves. Glass cases and robot floodlights are drawn by their own systems.
- **10+ per category:** 53 new upgrades, mostly multipliers on existing stats; new stats only where a number already existed in a config (`cave_in_chance`, `warmth_recover`, `climb_speed`, scanner times, tether speed, bucket lift trip and capacity, compactor squeeze, lamp count and reach, bridge count, museum tickets). Prices sit between the existing tiers of each category. They need a playtest.
- **Rejected:** a zip line instead of bridges (the builder bear's zipline stays a Bearville look; a bridge is walkable for players and bears alike); one placeable kind per input action (the build menu already had 8 keys; cards can now call a function instead).
- **Expedition tab:** says a rumour of something big lies at the bottom, never the giant find's name until it is claimed (Avery).

## 2026-12-20: Many conveyor systems, built from blueprints (Avery)
- **Decision:** the team can build as many Hoppers, Block Compactors and Trading Chutes as it likes, and belts between them. Each one starts as a **blueprint**: you pay to place it (the first of a kind $500, each next one $1,000 more, counting built ones and blueprints; belts $50 per metre), it stays saved where it is until it is built or cancelled (X: the money and the ice come back), and you fill it with ice from your pack (E; machines 200 lbs-ish, belts about 12 L per metre; several trips are fine). The outline glows blue and fills in with the machine's own colours from the bottom up (a belt from its start to its end). The upgrades (Hopper, Conveyor Belts, Trading Chute) still unlock each kind.
- **Lines:** every hopper has its own line, traced along the belts to the first compactor, chute or the bear shop it reaches; every compactor sends its blocks down its own line to a chute or the shop. A connected line claims its belts, so a belt carries one line. Robots throw to the nearest hopper with room.
- **Build flow (Avery):** no N key. Pick the belt in the B menu, click the machine it starts at (or the ground), click the ground for each bend, click the machine it ends at or press E. Long clicks split into belts of at most 10 m. Machines show a see-through outline where you look; left-click places, the wheel turns it, Esc or right-click stops. Tools don't swing while placing.
- **Trading Chute:** a machine that sells whatever a belt brings it, so belts don't have to reach the bear shop (Avery asked for a name: "Trading Chute"). The shop still takes a belt too.
- **Blocks 1.5x:** blocks start at 1.5 times the loose ice (was 1.6). Hydraulic Press, Block Polisher and the new Block Engraver (+0.4, $250,000 from 33 m) raise it.
- **The bear's stand moved to the pit's edge**, to the right of Bearville as you face it from the pit, so belts can reach it. The bear walks round the rim to town; the zipline and the deck's pole are gone.
- **Saves:** no schema bump. `AutomationSaves` reads the older one-hopper, one-compactor sections as lists, so those machines stay built. New section `blueprints`.
- **Night:** a hopper only puts loads on its line when `AutomationWork.works(spot)` allows it at both ends (the lighting thread sets the rule: lamps at night).
- **Bears and haulers:** the shop is now on the rim, so hauler bears also stand ladders up the pit wall on the way there. `HopperService.placed / pos / litres` and `ConveyorService.compactor_placed / compactor_pos` still describe the first machine, so code written for one machine keeps working; new code uses the lists (`hoppers`, `compactors`, `chutes`) and ids. Remove the single-machine fields once no caller reads them.
- **Code health (Avery asked):** blueprints are their own system (`features/blueprints/`) that knows nothing about conveyors; each system registers its kinds (`AutomationKinds`), so a future machine is one `BlueprintKind` plus a `host_build`. Line tracing is pure static code (`AutomationLine`) with its own tests.
- **Rejected:** paying when the blueprint is finished (Avery chose paying to place); a schema bump for the save change (other branches are bumping too; reading both forms is enough); taking built machines down (not asked for yet; belts can be taken down with X).

## 2026-12-20: Tools work with a full pack (Avery)
- **Decision:** a full pack no longer refuses a swing. The tool digs as usual, but the ice (or melt water kept by the Water Canister) is not collected, and the HUD flashes "PACK FULL! Ice isn't being collected" above the crosshair on every hit that would have collected something (Avery). Heat tools without the canister never warn: their water drains anyway.
- **Why:** with tools blocked, a player who got stuck in the ice with a full pack could not dig themselves out (Avery).
- **How:** `IceService._apply_carve` carves first, then calls `InventoryService.host_warn_full(peer_id)` instead of `host_add_ice` when the pack was already full. That broadcasts `pack_full_warning(peer_id)` (no state change); the HUD flashes for the local player. Becoming full also flashes it (replaces the old "Pack full!" message). Flash length, blinks and size are in `data/ui/ui_style.tres` (`pack_warning_*`).
- **Alternative:** let the tool work only when the player is stuck. Rejected: "stuck" is hard to detect reliably, and digging without collecting is harmless.

## 2026-12-20: Belt arrows show the real flow, not the click order (Avery)
- **Decision:** a belt that is part of the line from the hopper draws its arrows the way the ice really rides (away from the hopper), even if it was laid the other way round; those arrows are bright green and slide at the belt speed. A belt not joined to the line has still, orange arrows from its first click to its second, which is the way it will run once it is joined from that end. `AutomationLine.flow` works this out from the traced line, so the view and the rules can't disagree.
- **Why:** the line trace already lets belts join either way round (DECISIONS "Pit automation"), so the click order alone can lie about where ice goes. Colour plus motion also shows at a glance which belts are hooked up.
- **Alternative:** make belts one-way (ice only rides a to b) so click order is the truth. Rejected: it would break lines people have already laid and saved.

## 2026-12-20: Bearville takes longer per layer (Avery)
- **Pace (Avery: Firn ran out long before Glacier Ice, then Glacier Ice ran out at once):** 41 buildings instead of 23 (a third ring of homes at 20 m, town square 20 m past the rim, great hall at the far end), each costing 500 L x 1.12^n (about 430,000 L in all, was 220,000 L), and each layer lets the bear finish about 6 more (2, 11, 17, 23, 29, 35, 41). So Firn now builds up to about 10,300 L (21,000 lbs) sold, Glacier Ice to 24,400 L, Blue Ice to 52,300 L. The first 4 buildings cost about the same as before, so hiring bears (3 igloos) comes at the same point.
- **Less per trip (Avery):** the bear rides over every 500 lbs (was 1000 lbs), so each visit adds a smaller piece.
- **No banking past the waiting building (B-029):** while the bear waits for deeper ice, sales count only up to the waiting building's cost. Before, every litre was kept and the next layer's first sale spent it all, building that layer's whole share at once. Alternative: keep banking but spend it one building per trip (the bank would still skip the next layer's ice colour and pace).

## 2026-12-20: Bears find their way, diggers dig out finds, machines stop selling on their own (Avery)
- **Pathfinding (Avery: "add pathfinding for the worker bears"):** `WorkerPaths`, A* on a 1 m grid in world space. Each cell's height is the camp deck or boardwalk where they are, the top of the ice inside the rim (`RobotBore.start_y`), or the snow outside; heights are cached and dropped when the ice changes. A step up or down of up to 0.7 m is walked; a taller one is a ladder edge (straight moves only) that costs 8 extra cells unless a ladder stands there already, and the bear stands it when it gets there (`MachineService.host_place_bear_ladder`, not counted against the team's ladders). The route is then pulled straight over easy ground (idea from the Bearville thread, whose own `WorkerPath` was dropped in favour of this one so there is one pathfinder). Search is capped at 6,000 cells and falls back to a straight line. Alternatives: Godot's `NavigationServer3D` (needs a navmesh rebaked every time the ice is cut, slow on this terrain and blind to ladders); a 3D voxel graph through tunnels (far more cells; the grid follows the top surface, so a bear in a tunnel walks to the shaft above it). Bears still don't collide with players.
- **Diggers dig out finds (Avery):** a digger with no dig mark takes the nearest find nobody else is on, that its bore can reach (`WorkerFinds.nearest`). It digs a shaft beside the find on the camp side from the top of the ice to just under the find, then 8 columns in a ring round it and one over its top, all with `CarveOp.ROBOT_TIER`, so the 0.3 m ice shell (the "cube of ice") stays for the player to chip. Digging a find is 4x a normal bore's rate (`find_dig_multiplier`, a tuning guess to keep the wait short; adjust after playing). Then it climbs out, runs to camp, jumps and waves (arms up), and every player is told. E on it (`request_guide`) walks it back to the find; once the find is freed it takes the next nearest. Its ice piles up for haulers or is delivered like any digger's. A dig mark still wins over finds. Find jobs are saved.
- **Beams for diggers digging finds:** `WorkerService.host_brace` before the first bite of a find, same rule as bores (B-028 entry).
- **No machine sells by itself (Avery: "a conveyor belt going directly to the store, or a hauler bear ... or the player can manually bring product to the store"):** the hopper holds its ice (E fills your pack; haulers fetch it) unless belts join it to the compactor or the bear shop. The compactor keeps its blocks (up to `compactor_stock_litres`, 2,000 L; full -> the line stops) unless a belt runs from it to the bear shop, where they sell at 1.6x. Belts may now be laid on the camp deck and the boardwalk so they can reach the shop. A hauler set to "Hopper" never fetches from the hopper or compactor (it would only carry ice in a circle).
- **Code split:** `ConveyorBelts` (belts, placing, tracing) became the base class of `ConveyorService`; the job board became `WorkerBoard`; find jobs are a child node `WorkerDiggers`; debug lines moved to `WorkerDebug`.

## 2026-12-20: Death, game over and sleeping through the night (Avery)
- **Decision:** freezing on a night without a jacket and being caught in a cave-in kill the player (Avery). Alone, death is game over: the game pauses behind a game-over card and "Load last save" reloads the level from the save file. Every save is held from the moment of death (`SaveService.hold_saves`), so neither the autosave nor quitting can write the death over the last save.
- **Night cold:** warmth drains at 0.4 a second at night anywhere outside the tent unless the team owns the Insulated Jacket or the Expedition Parka (`night_proof_upgrades`), about 4 minutes from full warmth. Night is 12 minutes, so a jacketless player has to sleep or shelter. Owning a jacket makes the night harmless at the surface; deep cold still works as before. By day a deep freeze still sends you to camp (Avery only asked for deaths at night and from collapses).
- **Cave-ins:** anyone within 0.8 m of where the roof falls is crushed (injury), anyone else inside the 1.5 m rubble is buried and suffocates. The 3 s warning stays, so you can still run.
- **Co-op:** the save belongs to the host and loading it would throw every friend out, so a player who dies in co-op gets the same card with "Wake up at camp" instead (a cave-in still costs half the pack). Alternatives: end the game for everyone when anyone dies (harsh, and a friend's mistake wipes the host's progress), or spectate until everyone is dead (needs a spectator camera; could come later).
- **Sleeping:** the sleeping bag lies in the camp tent. From 90 s before sunset and all night, E on it gets you in; once every player in the game is in the bag (alone: at once) the host jumps to sunrise. That sunrise fires as a fresh one (a new day: bears are paid), unlike a cheat or load jump, because a night really passed. Sleeping also saves the game, so the bag doubles as a save point.
- **Not saved:** who is asleep and whether you are dead. A loaded game starts with everyone awake and alive.

## 2026-12-20: Smooth digging (Avery: "dug out ice is too sharp, difficult to walk through")
- **Decision:** two kinds of smoothing, each a number in `data/ice_config.tres`:
  1. `carve_blend_ratio` (1.0): each chip blends into the dug ice next to it over `blend = radius x ratio` metres (capped at 3 cells), a smooth max instead of a hard one, so the ridge where two chips meet is rounded off.
  2. `carve_smooth_passes` (2): after a chip, the points it changed near the surface are moved towards the average of their neighbours, only ever towards air. Thin fins and spikes wear away; flat and hollow surfaces don't change, so it never digs on its own.
- **Sync and saves:** both change the ice, so the host puts `blend` and `smooth_passes` in every `CarveOp` (sent as `b`, `p`); every PC cuts the same. Old ops and saves without them carve with hard edges. Hard layers, the rock skin and camp posts stay protected: smoothing only touches points the chip itself was allowed to change.
- **Measured** with `tools/screenshot_tunnel.gd` (a scripted 3.5 m steel pickaxe tunnel at 3.8 m depth, about 900 swings): the player walks 3 m into the smooth tunnel (1 m into the old one, stopped by a ridge). Chip cost goes up about 10 % (plasma cutter about 24 ms instead of 21 on the cloud machine, which varies 20 to 37 ms run to run).
- **Trade-off:** rounding the ridges removes the ice that formed them, so in a tunnel each swing removes about 1.8x as much ice as before (about +45 % in a random block test). Digging is faster and the pack fills sooner. Ask Avery whether to keep the faster digging or win it back (smaller chips, cheaper ice).
- **Rejected:** relaxing the mesh vertices (no extra ice, but each vertex may only move within its 6 cm cell, too little for the big ridges, and new ice took about 5x longer to appear: 0.4 s to 2.7 s after a burst of jackhammering); lower tool roughness (0.25 to 0.12 made no visible difference; the ridges come from chips meeting, not from each chip's lumps); a global blur of the ice (would also round untouched ice and finds' hollows).

## 2026-12-20: Upgrades as a tech tree (Avery)
- **Decision:** the shop is a tech tree instead of a list. 10 categories: Tools (Digging tools and Heat tools paths), Pack, Skills, Automation (a Bears path and a Robots path), Production, Survival, Exploration, Bearville, Museum, Trade. Each upgrade names its category (and path) in its `.tres`; cards sit one column right of the upgrade they need, laid out by `TechTreeLayout` from the existing `requires` links, so no positions are stored. An upgrade that needs one from another category (Hair Dryer needs the Find Scanner, the jackets need the Ice Pick) starts a line and says "Needs X (in Exploration)".
- **New upgrades** so every category has a tree: Bears (Sharpened Claws, Hauling Sledges, Ice Claws), Robots (Diamond Drill Bits, Turbo Bores), Production (Hydraulic Press, Block Polisher), Bearville (Recruiting Posters, Fish Market, Builder Sleds, Quarry Carts), Museum (Owl's Appraisal, Glass Display Cases, Grand Opening). They are plain stat modifiers, read where the number is used.
- **Dropped:** the old "Shop" list tab and the "coming later" tool cards. Collection bonuses (Museum) and selling sawn blocks (Trade) are left for later.

## 2026-12-20: Bears walk open air only; diggers dig a staircase of ladders (Avery)
- **Walk grid:** bears path over floors, not one height per cell. Each 0.5 m column is read top down (0.25 m steps through air, about 1 m through ice, edges refined) into floors with at least 1.3 m of air above, so tunnels, landings and bore bottoms are all walkable and ice never is. Columns are cached and dropped where the ice changes; a search stays within 10 m of the box around its two ends, so a way that doesn't exist costs at most a few thousand columns. First search over fresh ice about 0.4 s, later ones about 50 ms (headless, test machine). No path means no walk: haulers skip that source for 10 s, diggers wait and look again every 10 s.
- **Ladders:** a new ladder needs the lower column open past the higher floor and its own line clear of ice. Standing ladders are links between the floor at the foot and the floor beside the top. `MachineService` now only replaces a bear ladder within 1 m that also reaches the same height (a longer ladder in the same bore), so a staircase's ladders stay; bear ladders 10 -> 40.
- **Staircase of ladders, not steps:** Avery asked for steps or ladders, "whatever would be most efficient". A ladder climbs 1 m in 0.8 s (climb 1.2 m/s); walkable steps (0.5 m up per 0.9 m) take 1.6 s per metre and would need a ramp longer than a sector is wide. So a digger digs stages 2.5 m tall, each 0.7 m across from the last and turning a quarter (centre, east, north, west, south, east, ...), leaving the floor above as a landing, and stands a ladder in each finished stage. Stair bites are balls (reach 1.8 m up) instead of the Ice Robot's 3.6 m capsule, so a stage never cuts the landing above it. Ice Robots still bore straight down.
- **Walk surfaces:** other systems (a bridge) give bears floors with `WorkerPaths.set_walk_surfaces(boxes)` instead of reaching into the grid.
- **Haulers:** a source that stopped because it is full (digger pile, robot bin) is fetched first, then the most ice. Hauling Sledges was already applied to every pickup; only its description named robot bins.
- **Sawn blocks on the floor (Avery 2026-12-21):** haulers carry a whole block up to `loose_block_litres` (200 L, times Hauling Sledges) to the bear shop, one hauler per block, sold at the block price with the block's own layer rate (B-031). Bigger blocks still need sawing. Taking it goes through a new `IceBlockService.host_take_by_bear`, so the sawing system still owns its blocks.

## 2026-12-19: Window stretch mode canvas_items, aspect expand (Avery)
- **Decision:** `display/window/stretch/mode = canvas_items`, `aspect = expand`, base size 1600 x 900. In a bigger or fullscreen window the UI scales up with the window height and the 3D view fills the whole window (wider screens just see more to the sides).
- **Why:** with no stretch mode the UI stayed at 1600 x 900 pixel sizes, tiny on a big screen; Avery asked for the game to fill a fullscreen window.
- **Rejected:** `viewport` mode (renders 3D at 1600 x 900 and blurs it up); `keep` aspect (black bars on non-16:9 screens).

## 2026-12-19: Ice around sealed pockets is not drawn (lag fix, BUGS B-033)
- **Decision:** while the camera is in the open air, the pit draws only chunks whose air connects to the open air (`PitAirMap`). Pockets nobody has opened (find hollows, hidden caves, a tunnel a cave-in sealed) are skipped, whatever made them and however far away they are.
- **Why it can't change the look:** the ice is opaque to other ice (ice shader pass 4: the view through comes only from the opaque scene), so ice behind ice is always painted over. Finds, rock and machines are not ice and are still drawn.
- **Safe side:** air is joined in blocks of 4 cells that overlap by a grid point and count as air if any point is air, so pockets can only merge, never split; chunks changed since the last pass are drawn; inside a pocket or the ice everything is drawn. The pass runs on a worker thread (about 0.2 s after a dig, 2 s once for a new pit, during which everything is drawn).
- **Alternatives tried:** (1) Godot occlusion culling with each chunk's walk mesh as an occluder: cut draw calls a further 50 %, but it also hides opaque things behind thin ice (a ladder, a robot, a friend in a tunnel), which the ice shows through within a few metres. Not used; finds could opt out, but everything else would need to as well. (2) Drawing ice front to back (sorting offsets) so hidden ice fails the depth test: within run-to-run noise in the software-GPU test, and needs updating every frame. (3) The B-018 distance limit for buried hollows stays: it also covers hollows next to open air (in the same block).

## 2026-12-19: Hauler bears walk, players mark dig spots, bears stand ladders and beams (Avery)
- **Haulers walk now** (Avery: "the hauler bears should take ice from the digger bears and bring it to the bear shop", B-028). This drops the 2026-12-14 "no walking bears" rule for haulers only. A trip is a fixed timeline (`WorkerHaul`: walk to the bore, climb down, load for 2 s, climb up, walk back) at 2.4 m/s walking and 1.2 m/s climbing, so the host sends a trip only when it starts, at the pickup and at the end, and every PC moves the bear along the same timeline. No pathfinding: the bear walks a straight line from the shop to the bore and the view sets it on the ground (the camp deck, or the first ice below the sky). Trips aren't saved; after loading, haulers start again from the shop.
- **Where the ice comes from:** the digger (or Ice Robot, Avery) with the most ice not already being fetched, once it has 15 L. With at least one paid hauler, diggers pile their ice beside them (up to 240 L, then they wait) instead of carrying it; with none, they carry it themselves as before. A load is 60 L.
- **Where it goes (Avery):** the bear shop by default, or the hopper, a switch per hauler in the bear list ("Ice to: Bear shop / Hopper"). A full or missing hopper falls back to selling at the shop.
- **Ladders (Avery):** a hauler stands a ladder on the bore's wall toward the shop when the bore is deeper than `MachineConfig.ladder_min_height` (1.5 m), and a longer one once the digger is 1 m past its foot. These are ordinary ladders players can climb and take down, marked `bear`, and they don't count toward the team's 6 (up to 10, `max_bear_ladders`).
- **Dig marks (Avery):** right-click the pit's ice (with bears hired) to mark where a digger starts; right-click near a mark to take it away. A digger on an automatic sector moves to a new mark at once; otherwise the mark waits for the next digger (a new one, or one that finished). The mark keeps the clicked height, so a digger can start on a tunnel floor. Up to 6 waiting. Same placement rules as a robot (inside the rim, not under the deck, clear of other bores).
- **Beams (Avery):** before a bite, a digger whose bore opens under a deep, unbraced ice roof (`CaveInService.at_risk`: 7 m down, roof within 3.2 m) stands a support beam beside the hole. Bear beams don't use the team's beam upgrades (up to 12, `max_bear_beams`). A bore under open sky never needs one.
- **Code split:** `WorkerService` grew past 300 lines, so the crew part (bear list, hiring, wages, roles, sync) moved to a base class `WorkerCrew`, and marks and hauler trips are child nodes (`WorkerMarks`, `WorkerHaulers`) with their own `request_*` / `_apply_*` / `_on_*_applied`.
- **Alternatives:** a navmesh with real pathfinding (the dug pit changes all the time, so it would need rebuilding constantly; too costly for now); instant transfers with a walking animation only (looks like the bug again).

## 2026-12-19: Saws cut drawn lines; ice blocks (Avery)
- **Ask (Avery):** "the handsaw and similar tools [should] have the player able to draw a line in the ice and the saw cuts where the player drew ... actually cut chunks out of the ice. The player must cut large chunks into smaller pieces to be able to sell them." Before, the hand saw chipped like every other tool.
- **Decision:** the Hand Saw and the Chainsaw (`saw_depth` > 0) no longer chip. Hold the tool button and drag to draw a line; let go and the saw works along it (0.5 m/s hand saw, 1.6 m/s chainsaw), then cuts a 9 cm groove straight into the surface, 35 cm deep (chainsaw 70 cm). A groove that walls a piece of ice in (a closed shape, or lines that meet other cuts or open air) frees it as an ice block, levered off at the bottom of the cut. Blocks up to 40 lbs (20 L) are picked up with E; heavier ones must be sawn (or chipped) into pieces first. Sawn blocks sell for 1.25x the same ice chipped out.
- **Why levered off at the bottom:** a saw that only cuts down could never free a block from a flat floor otherwise. Real ice quarrying works the same way (cut grooves, then break the block off its bed).
- **Grooves are sawdust:** at first the groove's ice went into the pack, but one 60 cm square filled the starting pack (121 lbs), leaving no room for the block. Now only crumbs (freed pieces up to 3 L) go into the pack.
- **Not near finds:** ice in a find's soft zone never comes out as a block (the find would be left floating in a moving block). Near a find you chip by hand, as before. Saw grooves still hurt a find they cut through (impact checked over the whole groove).
- **Same on every PC:** only the line (a few points) goes over the network; each PC cuts the same grooves and finds the same blocks, with the same ids. Blocks are saved (section `ice_blocks`) and sent to joining friends with the rest of the dig.
- **Alternatives:** physics blocks that tumble (not the same on every PC without sending every block's position, and blocks would need their own collision from voxels each frame); cuts along the view direction (angled cuts are harder to aim and the "levered off" rule needs one flat bottom); keeping a click-to-chip on the saws (Avery said the saw felt like every other tool).
- **Limits:** a block is only found if it fits within 1.2 m of the last cut (`search_margin`); blocks drop straight down only, they don't tip or slide; at most 150 blocks lie around at once (more cuts then free no more blocks until some are picked up).

## 2026-12-18: Ice shown in pounds (or kilograms), bear builds every 1000 lbs (Avery)
- **Decision:** every amount of ice the player reads (pack, robot bins, hopper, compactor, bucket lift, bear stand, messages) is a weight: pounds by default, kilograms if picked in Settings > Ice weight, always a whole number (Avery). Prices on the bear's board are per lb (or per kg).
- **Inside, the game still counts litres.** Carving, packs, saves, prices and network messages all stay in litres; only text is converted (`core/ice_weight.gd`, `IceWeight`), at 0.917 kg per litre of ice (`data/settings/settings_config.tres`). So no save, upgrade or balance number had to change, and switching units is instant. Debug overlay lines stay in litres (for us, not players).
- **Messages from the host** (`Net.notify_peer`) carry `IceWeight.tag(litres)` and the reader's HUD turns it into their own unit, so in co-op each friend sees their own setting.
- **Bear trips:** the bear rides over to build once it has 1000 lbs of ice stored toward the next building (`VillageConfig.trip_lbs`, Avery), and when a building is paid off. Before, it went every quarter of a building (`build_stages` 4), which grew with every building (about 900 lbs a trip by the 10th building, much more later). A building waiting for deeper ice stops at `waiting_fraction` (75 %). The building costs are unchanged.
- **Alternative:** convert everything to kilograms inside. Rejected: it touches every config and save for no gameplay change.

## 2026-12-16: Upgrade and layer names in the title font (Avery)
- **Decision:** upgrade names (shop list, tech tree boxes and line names) and ice layer names (Tab menu) use Lilita One, Avery's "bold" font. The Tab menu splits each layer into a name line and a details line, since a Label has one font.

## 2026-12-15: Bears unlock with 3 igloos in Bearville, not at 3 m deep (Avery)
- **Decision:** hiring bear workers needs 3 igloos (or big igloos) built in Bearville (`WorkerConfig.igloos_needed`, `igloo_kinds`), instead of the 3 m depth milestone. The bears come from Bearville, so the town has to exist first.
- **Why:** Avery thought it makes more sense. Bearville's caps mean the third igloo needs Firn ice, so the timing stays about the same as before.
- **Kept:** the 3 m milestone still celebrates reaching the Firn, but unlocks nothing. The job board shows "build 3 igloos in Bearville (n/3)". The `bear_hire` cheat builds the igloos it needs.
- **With the UI pass (merged 2026-12-16):** E on the job board opens the bear list instead of hiring; its Hire button reads "Build 3 igloos in Bearville to hire (n/3)" until the igloos stand.

## 2026-12-15: Dug ice shows through the ice, fading with depth (Avery)
- **Problem (Avery, after the dark pit):** "I would still like to be able to see the ice I've dug." A tunnel dug just under the top was invisible from the surface: flat blue ice.
- **Cause:** dug spaces under the ice are drawn as ice surfaces, which are transparent, and the ice's view through only sees opaque things (the screen texture). Before the dark pit they showed faintly because the ice was 90 % opaque, which was also what let every deep find show (B-020).
- **Decision:** `PitDugMap` keeps, for every 0.24 m column of the pit, the depth of the top and bottom of the shallowest run of dug air below the original surface, in a small float texture (premultiplied so linear filtering gives soft edges). The ice shader (pass 5) marches up to 4.5 m into the ice along the view and shows dug space it meets as a pale hollow, fading over `dug_see_range` (1.6 m of ice) and with depth. Air made with the pit (find hollows and hidden caves, through `PitTerrain.subtract_shape`) is remembered and never shown, so finds and caves stay a surprise. The map updates at most 6 times a second while digging; a full rebuild (new or loaded pit) takes about 0.3 s on the test machine.
- **Alternatives:** a lower opacity again (shows deep finds, and dug spaces in the same chunk as the top face can be hidden by draw order); a full 3D texture of the dug ice (megabytes to upload on every dig in a 62 m pit); environment fog (can't tell dug from untouched ice).
- **Limit:** one run per column (the shallowest), so a second tunnel straight below the first doesn't show through it.

## 2026-12-15: Day and night (Avery)
- **Decision:** 12 minutes of day, then 12 of night (Avery), so a full day is 24 minutes of play. One clock number (`elapsed`) owned by the host, saved, advanced on every PC each frame and re-sent every 10 s. Sending it every frame would cost a message per frame for something that moves predictably.
- **Bear wages line up with the day:** bears are now paid at each sunrise, once per 24-minute day, instead of every 20 minutes. Avery's rule was "$50 a day", so a day is now the visible one. That is about 17 % less in wages per hour of play than before.
- **Light:** each expedition site keeps its own daytime sky and sun. The day/night look blends from it, so sites still look different. The moon is the same `DirectionalLight3D` as the sun: it fades out before swapping direction, so shadows never jump. The sky is redrawn 4 times a second, not every frame, because changing the procedural sky's colours re-renders its radiance.
- **Ice at night:** the ice shader's "light seen through the ice" is emitted, not lit, so it glowed in the dark. A new `sky_light` uniform dims it (to 12 % at night).
- **Headlamp at night:** the existing lights come on anywhere once it's dark (`on_at_darkness`), so the Headlamp upgrade is useful on the surface at night too.
- **Not done yet (ideas):** stars, gameplay changes at night (colder, rarer finds shown by moonlight, bears sleeping), a sleep / skip-the-night option.

## 2026-12-15: UI pass: fonts, hints, build menu, bear list, signs (Avery)
- **Fonts (Avery's picks):** Lilita One for titles, big numbers and short sign names; Quicksand (semi-bold, bold for keycaps) for everything else. Lilita One has only one weight, so it can't be the body font. Both are OFL, bundled in `assets/fonts/`.
- **Colours (Avery):** white, cream, ice blue and the soft green from the font samples, on dark see-through navy panels. All in `data/ui/ui_style.tres`.
- **One theme file for every Control** (`data/ui/ui_theme.tres`, set as the project theme) so old menus (shop, pit menu, title) changed without touching each one. It is built by `tools/make_ui_theme.gd` from `ui_style.tres` instead of being edited by hand, so the colours live in one place. Alternative: building the theme at runtime, but the project setting needs a file.
- **Fewer keys on screen (Avery):** the row of 17 keys is gone. Bottom-left hints change with what you are doing (belt half laid, pack full, deep enough for the tether, scanner owned); every key is in Settings > Show all controls and on F1.
- **B is the build menu (Avery).** B used to stand a support beam, so the beam moved into the menu and its action has no key of its own. The other quick keys (L, C, H, G, V, N, M) still work. Picking an item presses that item's own input action (`Input.parse_input_event`) after the menu closes, so each placer keeps doing the placing and aims where you were looking. Alternative: the menu calling each `request_*` itself, but that would copy the aiming code of five placers into the UI.
- **Bear list (Avery):** one scrolling list of every bear with a job icon button per job, opened from the job board (E, which used to hire straight away) or by right-clicking a bear. Hiring moved into the list.
- **Signs (Avery: text must always fit, signs may grow):** floating signs (`SignTag`) measure their text and size a rounded backing to it; signs on boards grow the board (`UiStyle.fit_board`). Floating signs over bears, robots and machines show only within 12 m and fade out; landmark signs (tool shop, bucket lift) always show.
- **Icons are rendered from the game's own models** (`tools/make_icons.gd`) so they match the world and change when a model does. No bought icon pack yet.

## 2026-12-14: Bear workers and pit depth milestones (Avery)
- **Bears alongside robots** (Avery: keep the robot). Hire at the job board on the camp deck: $500, doubling for each bear you have, $50 a day each. A "day" is 20 minutes of play, since the game only runs while you play (Avery: no offline progress). A bear that can't be paid stops until the next pay day instead of quitting, so a short run of bad luck isn't punished hard.
- **Right-click a bear to give it a job** (Avery): Digger (bores the nearest free sector, 4 L/s and 1.8 m wide vs the robot's 10 L/s and 1.4 m, same ice shell around finds), Hauler (empties robot bins so robots keep digging without a hopper), Conveyor operator (+0.25x block price, up to 2), Artist listed as coming later. The menu is a plain placeholder until the UI pass.
- **No walking bears** (Avery worried about lag): each bear stands at its work spot and plays a pose. Cost is one model per bear, no pathfinding.
- **Digging reuses the robot's code** (`RobotBore`, `IceService.host_machine_carve`) with its own `AutomationConfig`, as planned when the robot was built.
- **Milestones fit the 42 m pit.** The coordinator's 20 / 40 / 60 / 80 m bands are deeper than the pit, so they sit at layer tops: 3 m (hire bears), 7 m (Conveyor Belts + Block Compactor), 12 m (Second Ice Robot), 25 m (blast charges, later), 33 m (bear artist, later). Gated with a new `UpgradeDefinition.min_depth`. Depth counts every cut, robots' and bears' too, and resets with each new pit.

## 2026-12-14: Pit automation: Ice Robot, Hopper, conveyor line (Avery)
- **Decision:** Ice Robot ($3,000) -> Hopper ($3,000) -> Conveyor Belts + Block Compactor ($5,000) -> Second Ice Robot ($8,000), one line in the tech tree. Prices for the robot, hopper and second robot are Avery's; the conveyor price and the order (belts before the second robot) are a first guess.
- **Robots dig with real carves**, not a fake counter: one upright capsule bite (0.7 m radius, 0.15 m deeper each time) through `IceService.host_machine_carve`, broadcast as a normal `CarveOp`, so the bore is the same on every PC, saved with the ice, and the player can climb into it. A new tier value `CarveOp.ROBOT_TIER` cuts every layer but never inside `PitRules.shell_boxes` (each find's box + 0.3 m): Avery chose "keep digging, but leave a layer of ice around the find" over pausing.
- **Speed:** 10 L/s in 1x ice, divided by the layer's value ^ 0.5, so deeper ice earns more per second but not 35x more: about $5/s in Fresh Snowpack and $30/s in Primordial Ice before the compactor. A full 42 m bore takes about 6 hours of play. All in `data/automation/automation_config.tres`.
- **Online only** (Avery): the services tick in `_process`; nothing is caught up after time away.
- **Hopper and belts stand outside the rim** (Avery: not on the platform). Belts are free-placed straight pieces (N at each end) whose ends snap within 1 m; the line is traced from the hopper to the compactor on every PC from the belt list, so only the list is synced and saved.
- **Ice on the way** (chunks flying, loads on belts) is host timers plus a cosmetic animation on every PC from one RPC each; it is not saved (at most a few hundred litres).
- **Without a hopper** the robot's 400 L bin fills and it waits; E on it empties the bin into your pack. That makes the robot useful alone and the hopper the obvious next buy.
- **Kept modular** for Avery's "bear workers" idea: the bore math (`RobotBore`) and the hopper / line services don't know what does the digging, so a hired bear could reuse them.
- **Not built yet (Avery's later ideas):** charging console and battery, drill speed / range upgrades, robots that pick the nearest sector themselves, blast charges, heat drill, bear workers, ice as a build cost, moving the camp beside the pit with a bridge.

## 2026-12-11: Dark pit and headlamps (Avery)
- **Problem (Avery):** from the surface of a new pit you could see all the way down: every find, shaft and cave showed through the ice, so there were no surprises and the scanner wasn't needed.
- **Cause:** the ice was drawn at 90 to 97 % opacity, so every sunlit find under it showed through at 3 to 10 % whatever its depth; and the view through the ice (screen texture) only lost colour by absorption, so a find 6 m down was still a clear dark shape.
- **Decision:** ice shader pass 4. The ice is opaque to the scene behind it (`ALPHA = 1`; what you see through it comes only from the screen texture, as before). What's behind fades into the deep glow over `see_range` (1.2 m: faint at 2 m, gone by about 4 m), and is dimmed to the sunlight its own depth gets (finds aren't shadowed by the ice, so they were lit like the surface). Sunlight fades faster (`depth_light_falloff` 0.45, was 0.35) and much further (`depth_light_min` 0.05, was 0.18): about a third of the light at 2 m, 10 % at 5 m.
- **Lights:** `Headlamp` on the local player's camera: a faint 2.5 m glow below 1 m (you can always see what you chip), a 7 m beam with the Headlamp ($500) and a wider 14 m beam with the Miner's Lamp ($5,000). The ice shader's own `light()` already leaves lamps undimmed, so they light cut ice normally. No shadows (the ice casts none). Lamps are team upgrades; the lights are per-PC, like warmth, so nothing is sent.
- **Scanner:** still glows through any depth of ice (its glow is drawn after the ice with no depth test).
- **Alternatives:** environment height fog (one fog colour, which the expedition sites already use for haze above the ice); limiting the draw distance of buried ice (B-018 already does that for performance, but finds are opaque and showed anyway).
- **Known limit:** a find already dug free and standing in open air deep down is still lit by the sun (it isn't ice). Other players' lamps aren't shown to you.

## 2026-12-11: Each kind of find at most once per pit (Avery)
- **What:** `PitFindPlan` no longer buries copies of kinds not collected yet (`missing_find_copies`, `missing_spots_bonus` removed) and no longer repeats kinds to fill spots; mounds no longer wrap their pool either. A layer with more spots than unused kinds gets fewer finds. Slot counts (`find_spacing`, `layer_spots`) are unchanged, so they fill up as the catalog grows to Avery's ~150 kinds. Co-op is covered for free: every PC builds the pit from the same seed and `wanted` list.
- **Why:** Avery saw 4+ arctic foxes in one pit (seed 1373197632, Standard: tin can x3, fox, boot, hare, bone, pine cone x2 or x3).
- **Cost:** today's catalog has 42 buried kinds, so a pit holds about 25 finds (60 % cap) instead of 53. A skipped find no longer has a second copy in the same pit; with 15 % of finds skipped, finishing the collection now takes 3 expeditions usually and 4 to 5 sometimes (was 3 at most). Filling every Standard slot needs about 90 kinds (53 / 0.6); Large needs about 170.
- **Alternatives:** keep copies but cap them (still duplicates); cut the spacing slot counts to today's pool (Avery: no, the catalog is growing to ~150).

## 2026-12-09: Caves, cave-ins and deep cold (Avery)
- **Caves:** carved from the pit's seed when a pit is made, so only "which chests are open" is saved and synced. About one per 24 m square of pit per layer from Firn down (Standard: one per layer, Large: two). A cave is a chain of 3 to 5 round rooms with a flat floor (union of spheres, cut by a floor plane): a true distance function, so the existing `PitVolume.subtract_shape` carves it with block skipping. Thin or crowded layers get a smaller cave. Each chest gives the next hidden upgrade (new `UpgradeDefinition.hidden`, never sold) or money once all six are found. Chests glow through the ice so a cave can be spotted. Placeholder art (no Tripo, Avery).
- **Cave-ins:** host-run. Only under an ice roof (ice within 3.2 m above the feet: tunnels and caves, never the open pit), 7 m or deeper, not within 2.5 m of a find's soft zone (rubble must not fill a find's hollow), and not within 5 m of a support beam. 7 % per 5 s check, 3 s warning, 45 s cooldown per player. Rubble is added with a new `PitTerrain.fill_shape` (the mounds' `PitVolume.add_shape`, plus remeshing), the same on every PC from one RPC with the spot. Penalty: half the pack and a trip back to camp; deliberately mild so it is a reason to buy beams, not a run-ender. Old saves load fine (no caves in their ice; chests then sit in solid ice and can be dug out).
- **Support beams:** an upgrade with a count (stat `support_beams`), stood up with B where you stand, held like ladders: a synced list saved with the pit. A beam needs a roof within 4 m.
- **Deep cold:** warmth belongs to the player's body, like position and crouch, so each PC runs its own `ColdMeter` and nothing is sent or saved. That keeps it lag-free and needs no host rules; the only effects are on the player's own movement (walk speed) and position (back to camp), which the owning PC already controls. Jackets are ordinary team upgrades (stat `cold_drain`, read by every PC). Numbers: about 3.5 min at 12 m, 90 s at 30 m, 67 s at 42 m without a jacket; x2 with the Insulated Jacket, x4 with the Parka.
- **Alternatives:** caves stored as their own save data (bigger saves, no gain since the seed decides them); random cave-ins anywhere deep (would hit players in the open pit where no roof can fall); cold as host state (lag on a client's own movement for no gameplay gain).

## 2026-12-09: Co-op over the internet uses Tailscale for now, plus a version check
- **Decision:** for the first two-computer test (Avery and a friend), the game keeps its LAN (ENet) co-op and the guide (`docs/COOP_TEST.md`) recommends Tailscale when the two computers are not on the same Wi-Fi. Tailscale is free, needs no router setup, and gives each computer a 100.x address the game already lists as a LAN address.
- **Version check:** a joining PC sends an 8-character code made from the ids and prices of every tool and upgrade, the save schema and the pit layers. The host refuses a different code and the friend is told to download the same version. Mismatched downloads were the most common way co-op broke in testing.
- **Title screen:** Co-op with a friend > Host (always a Large pit, Avery) or Join by address, so a friend doesn't have to find the Co-op tab first.
- **Alternatives:** Steam (needs the GodotSteam plugin installed and a Steam friend; still supported, but not needed for a first test); port forwarding (router setup for a non-programmer); a relay server (costs money and ops work).

## 2026-12-09: Bearville waits for deeper ice (Avery)
- **Problem (Avery):** 9 buildings after about 6 m of digging and 5 or 6 finds. Avery wants the town to grow over the whole dig.
- **Decision:** each layer of ice lets the bear finish only so many buildings (`buildings_per_layer` in `data/village/village_config.tres`: 2, 4, 7, 10, 14, 18, 23 for Fresh Snowpack down to Primordial Ice). At the cap the next building stops at its last stage and the stand says which ice the bear needs. Litres sold meanwhile are kept, so selling the next layer's ice finishes the waiting buildings at once (a small reward for going deeper). Litres also got steeper: 500 L x 1.22^n (about 220,000 L for the whole town, was 130,000).
- **At 6 m (Firn):** at most 4 buildings, about 2,800 L. Glacier Ice (7 to 12 m) allows 7.
- **Alternatives:** only steeper litres (Avery dug a lot of shallow ice, so litres alone can't follow depth); counting depth reached instead of ice sold (the bear builds from what it buys, which keeps the "made of deeper ice" story). Bigger buildings for later expeditions are planned in the expeditions thread.

## 2026-12-09: Ice darkens with depth; creases and facets shade (Avery)
- **Decision:** the ice shader (pass 3) dims sun and sky light the further below the original ice top a surface is (`top_y`, set by `PitTerrain.build()`; `depth_light_falloff` 0.35 per metre down to `depth_light_min` 0.18), and turns deeper cut ice bluer (`depth_tint`). The glow of ice seen through ice comes from deeper, darker ice when you look down (`see_depth`), so the pit fades to dark blue instead of showing its bottom. Absorption is a bit stronger (1.1, 0.5, 0.28 per metre). Cut ice takes some sunlight like snow (`cut_diffuse`), so facets that face the sun are brighter.
- **Creases:** the mesher stores how open each vertex is (vertex colour blue, an SDF ambient-occlusion test 1 and 2 cells out along the normal, `IceMesher._openness`), and the shader gives creases less sky light (`crease_strength`). Two steps only, so it stays inside the 2-cell margin the pit copies around each chunk.
- **Lamps are not dimmed:** the shader has its own `light()` (lambert + GGX, like the built-in one) that fades only directional lights with depth; sky light fades through `AO`. The chamber's lamps still light its ice normally.
- **Alternatives:** screen-space AO (Godot's SSAO skips transparent objects); real shadows from the ice (very costly with 300,000+ triangles, see B-013); darkening ALBEDO directly (would also darken the chamber lamps).
- **Known limit:** there is no lamp on the player yet, so the deepest layers are dim (18 % light). A headlamp would be the natural next step if it is too dark.

## 2026-12-09: Expeditions, finds spread across expeditions, walk-in museum (Avery)
- **Expeditions:** after the giant final find is claimed, Tab > Expedition starts the next expedition: a new site (5 sites in `data/expedition/sites/`, each with its own sky, fog and sun; they repeat after the fifth) and a new pit with a different giant find. The collection, Bearville, money, tools and upgrades carry over (Avery: museum and bears stay; prestige maybe later, not built). Restarting the pit inside an expedition keeps its giant find. Alternatives: a reset with permanent bonuses (prestige; Avery said not now), or one endless pit.
- **Finds across expeditions (Avery: one playthrough never has every find; all collected after 2 to 3, never 5):** `PitFindPlan` picks the kinds per pit. Each layer holds at most 60 % of its pool's kinds and the pit at most 60 % of all kinds; kinds not collected yet are picked first and buried up to 3 times; each layer gets at least pool / 2 spots (deep layers had only 2 spots for 6 kinds), and later pits may give a layer 50 % more spots for those copies. Layers pick deepest first so the cap never starves the bottom. The missing list is frozen when the pit starts and saved with the seed (`PitService.wanted`), so every PC and every reload builds the same pit.
- **Measured (tests/pit/test_find_spread.gd):** with today's 42 kinds and with 150 stand-in kinds (Avery's target), a player who frees everything in each pit has every regular find after 2 expeditions in Small, Standard and Large pits (12 seeds each); one who misses 15 % of finds at random needs more than 3 expeditions in under 10 % of runs. The first pit never holds all kinds.
- **Giant finds:** Avery chose a separate Giant Finds Hall: one giant find per expedition (ones not found yet first, never the one just claimed), outside the 2 to 3 expedition promise.
- **Museum:** a building past the rim instead of on the deck (11 x 11 m deck has no room for a hall), reached by a boardwalk at `walkway_degrees` 250 (opposite Bearville; mounds keep clear of it). Stand by ice block size: tables under 1.2 m, podiums to 2.6 m, large stands above, plinths for giants; models are shown scaled down to fit the stand. With many finds the hall adds lanes and grows wider rather than longer than 40 m (150 finds: test checks under 120 m in all). Labels use billboarded text so they read from any side. Records now keep `first_found` (unix time, stamped on the host) and `expedition`; older records show "Found before records began".
- **Old saves:** no migration needed. No `expedition` section = expedition 1; no `final_id` = giant find by seed as before; no `wanted` = no preference.

## 2026-12-09: Code quality check after the new tools (PR 19)
- **Decision:** a small cleanup with no gameplay change. `PitChamber` and `PitSurroundings` had the same 20-line "mesh plus collision from triangles" builder; it is now one static `PitSurroundings.faces_body()` (the chamber's walls still cast no shadows). Tool swing animations were compared as bare numbers (0, 1, 3) in `ToolView`; they are now `ToolDefinition.Motion` (the numbers in the tool `.tres` files are unchanged).
- **Left alone on purpose:** the ice renderer files (`features/ice/*`, `pit_surface.gd`, `pit_terrain.gd`, `pit_mesh_queue.gd`, `pit_stuck_guard.gd`), because the ice shading and lag work is changing them right now.
- **Watch list for the next round:** `levels/pit_site.gd` and `features/pit/pit_volume.gd` are both at 293 lines and `machine_service.gd` at 286, just under the 300-line rule; the full test suite takes about 25 minutes.

## 2026-12-09: Late-game tools and beams (Avery)
- **Decision:** 7 new tools, so there is a new tool to save for in every layer. Ladder (each needs the one before): Toothpick, Spoon $35, Chisel $150, Ice Pick $600, **Hand Saw $1,100**, Steel Pickaxe $2,000, **Ice Auger $4,500**, Power Chisel $9,000, **Chainsaw $20,000**, Jackhammer $45,000, Thermal Drill $200,000, Plasma Cutter $1.2M, **Mining Laser $4M**. Heat tools (each needs the one before; the hair dryer still comes right after the scanner): Hair Dryer $600, Heat Gun $12,000, **Blowtorch $50,000**, **Steam Lance $150,000**, **Thermal Lance $900,000**. The Laser Cutter "coming later" box became the Mining Laser; the Nano Scalpel stays "coming later".
- **Which layer each one opens:** Hand Saw = Glacier Ice (like the Ice Pick, but more per stroke), Ice Auger = Blue Ice, Chainsaw = Ancient Blue Ice, Blowtorch and Steam Lance = Black Ice, Thermal Lance = Primordial Ice, Mining Laser = everything.
- **Rank vs tier:** `tier` stays "the hardest ice this tool cuts" (compared with `PitLayer.min_tool_tier`, unchanged), and a new `rank` orders the ladder, the tool bar and "best tool". Several tools now share a tier, so the old single number could not do both. Renumbering every tier would have changed the pit layers too.
- **Beams:** the auger, the lances and the laser cut a capsule (`beam_length`, from the hit along the aim) instead of a ball. `CarveOp` carries `length` and `axis`, so the op stays tiny and deterministic. The cut box is tight around the capsule (`PitCutShape.half_extent`), so a 2 m beam costs about the same as a plasma cutter chip (perf test: all under 0.5 ms headless). Damage is checked at points along the whole beam, so a lance can't pass through a find for free, except the Mining Laser, whose impact is 0 ("never harms finds" is its endgame reward).
- **Twist (Avery):** fast tools hurt finds and gentle ones don't. Chainsaw impact 3.0 with a wide damage core (60 % of the chip), Auger 1.2, Hand Saw 1.0, heat tools 0.2 to 0.4, laser 0. The tech tree shows "Never harms / Gentle on / Careful near / Rough on finds" and "Cuts down to ...", so the trade-off is visible before buying.
- **Code review fixes (before merge):** effects, the "too hard" hint and "layer reached" letters use the beam's hit end (`CarveOp.entry_point()`), not its middle, which could be 1 m deeper in another layer. The laser skips the damage check (impact 0), and damage points along a beam are at least 3 cm apart. Beam walls wobble along their length too. The find-safety thresholds moved to `data/tools_safety.tres`. Perf test also aims the big beams diagonally (the biggest cut box).
- **Known, not new:** the host doesn't check that a hit is within the tool's reach of the player (true before this change too); the 8 m laser makes a cheating client's reach a bit more noticeable. Worth a follow-up for co-op.
- **Tool bar:** 18 tools don't fit in one row, so it shows 11 around the held tool with "..." on the cut side. Keys 1-9 still pick the first nine.
- **Old saves:** nothing to migrate. A save that owns the Steel Pickaxe but not the new Hand Saw simply sees the Hand Saw as buyable.
- **Not measured yet:** prices follow the existing curve (about 2x per step); tune after a playtest. Models are placeholders built from shapes; Tripo models can replace them later.
- **Alternatives:** box-shaped chips for the Hand Saw (would need a different cut-skipping rule); a beam made of several ball chips (more ops on the network, rough walls); a separate "late tools" row (the ladder already reads well as one line).

## 2026-12-08: Bearville is a small town that grows with the ice dug (Avery)
- **Decision:** the village is a planned town of 23 buildings (`plan` in `data/village/village_config.tres`): fire pit first, then homes, the paved town square (5th), an ice tower (10th), the lodge (15th), and the great hall last. Homes stand in two rings around the square, special buildings at fixed spots (`special_spots`), with a street toward the camp where the bear arrives.
- **Pace:** counted in litres of ice sold, not dollars (Avery: proportional to how much ice you dig out). Building n needs 400 L x 1.2^n: about 7 packs for the fire pit, 3,000 L for 5 buildings, 10,400 L for 10, 75,000 L for 20, about 130,000 L for the whole town. Avery wants the whole town to take most of a full dig. Estimate of a full Standard dig: every upgrade costs about $3.9M in all, deep ice sells for $20 to $70 a litre with the Ice Broker licences, and the museum pays for finds too, so buying everything takes roughly 100,000 L; the deep pit (42 m) means more ice dug just to reach the finds, so a bit more. Not measured yet; tune `building_growth` after a playtest.
- **Partly built buildings (Avery):** each building goes up in 4 stages (`build_stages`). Once a whole stage is paid for, the bear rides over and builds it, so the town visibly grows every few sales, not after each one (Avery: "every few sales"). The partly built building takes the colour of the deepest ice sold for it so far; it gets its door, extras and collision only when finished. Saves keep the litres toward the next building, so a load shows it partly built. Alternative: one colour per sale on each block (shows every layer in one building) was skipped because the save would have to keep the colour of every block.
- **Was:** dollars, $60 x 1.42^n for 35 buildings in rows, which gave 5 buildings after a few surface finds.
- **Old saves:** existing buildings keep their ice colours and are re-laid out as the first buildings of the new plan.

## 2026-12-08: Deep pit: widening rim, a floor you dig through, and the final find's chamber (Avery)
- **Decision:** the pit is 42 m deep (layers 3, 4, 5, 6, 7, 8, 9 m; was 23.5 m), with the same 7 layers, tools and values. The rim gets wider going down: at height y it is the top rim times `PitConfig.rim_scale(y)` (1 at the surface, 1 + `outline_widen` = 1.5 at the bottom), so the rock wall leans outward like an upside-down cone. Grids grew to fit the bottom rim (Small 46 m, Standard 62 m, Large 82 m); the top rim sizes are unchanged, and find counts still come from the top area, so deep layers are roomier, not busier.
- **Under the ice:** `floor_gap_cells` rows of air sit under the last layer, so the bottom ice can be dug through like any other ice of that layer. Below is `PitChamber`, a round rock cave sized for the pit's final find (`final_find_scale` 0.8 of its block size = "near life-size", plus `chamber_margin` and `chamber_headroom`). A second flat sheet (`PitSurface.make_bottom`) draws the ice's untouched underside cheaply; a rock ceiling ring hides the edge between it and the wall.
- **Final find:** `PitLayout.final_find(config, seed)` picks one of the 5 (its own salted RNG, so the other finds don't move). It is not buried in ice any more (it would have needed a 60 m hole carved at pit build). Claim = walk up and press E on the plaque (my default; Avery can change it) -> `PitService._apply_claim_final` pays `base_bonus` and adds it to the collection, once per pit, saved as `final_claimed`. Falling into the chamber is capped at `chamber_fall_speed` 8 m/s (`PlayerController.fall_speed_limit`), so the 50+ m drop is safe (my default). A rope beacon teleports you back to camp.
- **FPS:** the chamber is hidden (not drawn) until the camera is in the last layer, and the big model is only instantiated the first time it is shown. Its lamps have no shadows and its rock casts none. Measured in the same spot on main and this branch: 2.7M vs 2.4M primitives a frame from the rim, 1.6M vs 1.1M from the camp; in the chamber 1.0M to 1.7M depending on the find. Pit build time is unchanged (about 10 s headless on this machine for Standard, on main too).
- **Data layout:** the rim is now per column (distance to the centre and rim radius, `PitOutline.columns`) plus per row (scale and the flat value, in `PitRules`), and chunk states are per chunk instead of per column (a chunk can be inside the rim low down and on the rim higher up). Far columns get a stand-in rim radius that gives the same clamped value at every height, so the cached grid stays exact without computing every angle.
- **Surface off the grid rows:** with 42 m the surface landed exactly on a grid row (700 x 0.06 m) and surface nets left holes in shallow scrapes; the top layer is 3.03 m so the surface sits mid-cell, like the floor (`floor_y` = 2.5 cells). `test_surface_and_floor_sit_between_grid_rows` guards it.
- **Old saves (schema 4):** a schema 3 pit can't fit the new grid, so the migration drops the ice, finds, ladders and ropes and starts a new pit of the same size; money, upgrades, the pack, the collection, letters and the village are kept.
- **Alternatives:** coarser ice deeper down (more complex, not needed for memory since storage is sparse); burying the final find in ice (a huge hollow to carve at every build, and you could never see it whole).

## 2026-12-08: Shop order: scanner, then the first heat tool; rappel hooks later (Avery)
- **Decision:** the Hair Dryer needs Find Scanner I first and costs $600 (was open from the start at $500). Rappel Hooks need the Steel Pickaxe and cost $6,000 (were open from the start at $3,000), so they show up when the pit gets deep enough to need them.
- **Why:** Avery's playtest: grip tape, then the scanner, then a heat tool felt right; the rope kit was offered before it was useful.

## 2026-12-08: Code cleanup pass (no new features)
- **Decision:** after pit round 5 and the bear village merged, one pass that changes no gameplay: the "pit or single block?" checks are gone (`GameSession.is_pit()` removed; the pit is the only kind of game since 2026-12-07), dead functions are removed (`SpecimenService.set_specimen`, `SpecimenShape.bounding_radius`, `UpgradeService.get_display_name`, `PitService.layer_name_at`, `PitVolume.is_changed`), and the two scripts over the 300-line rule were split.
- **Splits:** `PitVolume.extract()` now hands off to `PitRegion.from_volume()` (the dense copy is the region's job) and the mound fill loop moved to `PitCutShape.fill()` (next to `cut()`): `pit_volume.gd` 350 -> 280 lines. `levels/pit_site.gd` 308 -> 284 lines: all panels and cheats in `levels/pit_site_debug.gd` (replaces `level_common.gd`, which only existed for the old levels), the local player's gear in `levels/pit_player_gear.gd`, and the lift's spot worked out in one place (`_lift_spot`).
- **HUD:** the help line now starts with the pit's keys; it used to start with the old levels' keys ("Tab dig menu") until the services were bound, hidden behind the loading screen.
- **Save files:** the game only uses `pit_1.save` (`SaveService.has_pit_save()` merged into `has_save()`). A save without a "pit" section is still refused, as before. The save format did not change.
- **Kept on purpose:** the save migrations for schemas 0 to 2 (tested, and cheap; they protect any old save that is ever loaded), and the dense `IceVolume` carve code, which the ice tests and the dev benchmarks (`tools/bench_*.gd`, `soak_ice.gd`) still use. Removing that means rewriting those tools on the pit; worth it only if they stop being useful.
- **New tests:** the pack (`tests/inventory/`), rumor letters (`tests/rumors/`) and the Find Scanner (`tests/scanner/`) had none of their own; all three are quick unit tests without a level.

## 2026-12-08: Lag deep in the pit: cheaper ice shader and a Graphics setting
- **What we measured:** on this cloud machine (no real GPU) the game's own scripts take well under 1 ms a frame, even while chipping at the bottom of a 1.8 m hole, so the CPU is not the cause. Avery's two screenshots at the same 1.7 m depth show 21 FPS looking straight at a dug wall and 100 FPS looking out of the hole: the cost follows how much of the screen is ice, so it is the GPU drawing the ice shader. The ice is see-through, so every ice surface behind the wall you look at is drawn too.
- **Decision:** (1) the ice shader skips its bubbles-and-cracks pass on frosty cut ice (nearly all of a dug pit), where it could barely be seen. That pass was the most expensive part. (2) A Graphics setting with three levels (data in `data/settings/settings_config.tres`). **High** is today's look. **Medium** renders at 85 % resolution, has no MSAA or SSAO and lighter ice. **Low** renders at 70 % with no shadows or glow and the lightest ice. It defaults to High, so if a PC still lags, pick Medium or Low.
- **Not done:** we did not make the ice solid (no see-through). That would be much faster, but you could no longer see finds through the ice, which is the heart of the game.

## 2026-12-08: Pit sizes: Small, Standard, Large; co-op is always Large (Avery)
- **Decision:** a pit's size (`PitSize`: grid size and rim radius) is picked when it is made (title screen or Pit menu) and saved and synced with the seed. Standard is the old pit (about 38 m across). Small is about 29 m and Large about 52 m. Online games always make Large pits. Hosting is disabled until the current pit is Large, so a solo pit is never thrown away by hosting.
- **How:** `PitConfig.use_size()` switches the shared config before a pit is laid out or built. The camp is always the world origin, so the camp, lift (`lift_from_camp`), spawn and board don't move between sizes. Saves without a size load as Standard.
- **Playtime:** "Standard takes about 20 to 25 hours to free every find" is a target, not a measurement. Spacing is set from it (about 60 finds plus 3 mounds in Standard) and will be tuned from playtests.

## 2026-12-08: Find spacing by layer instead of a fixed count (Avery)
- **Decision:** each layer has `find_spacing`, meaning about one find per spacing x spacing m of pit. Fresh Snowpack is 8 m (about 16 finds in a Standard pit), then Firn 9, Glacier 10, Blue 11, Ancient Blue 13, Black 15 and Primordial 18 m (about 3 finds). Finds in one layer keep at least 0.6 x spacing apart, so they spread across the pit. When a layer needs more finds than its pool has kinds, kinds repeat.
- **Also:** the mitten, tin can, boot and pine cone are back in the top layer's pool. The 2 m mound clearance (B-009) keeps them from looking like a mound's find.

## 2026-12-08: Faster progression (Avery: still on the ice pick after 4 finds)
- **Decision:** Bigger Pack II now costs $800 (was $900; Avery asked for an $800 pack), Pack III $3,500 (was $5,000) and Pack IV $20,000 (was $30,000). Tools cost about half as much from the Steel Pickaxe up: Steel Pickaxe $2,000, Power Chisel $9,000, Jackhammer $45,000, Thermal Drill $200,000, Plasma Cutter $1.2 M. The Hair Dryer (the first heat tool) is $500 (was $1,500) so it's an early buy, and the Heat Gun is $12,000.

## 2026-12-08: The final find: a slot now, the big pit later
- **Decision:** `PitConfig.final_finds` holds the 5 giant final finds (being made in another thread). Each pit buries one, picked by its seed, at the bottom of the last layer. Near life-size finds (60 to 120 m) don't fit in today's 23.5 m deep grid, so the deeper pit that widens as it goes down is planned as its own round (GAME_DESIGN roadmap).

## 2026-12-08: Polar bear village and owl museum (Avery)
- **Decision:** the sell crate became a polar bear's stand. Ice sold counts toward the next building in Bearville, an igloo village on the snow past the pit rim (building n costs $60 x 1.42^n, 35 buildings, about $5 million in all). A building is made of the deepest layer's ice sold since the last one, each layer with its own colour. The bear rides a zipline from a pole on the deck to the village and back.
- **Why the zipline:** the bear has to cross the pit, and the ice under any walking path may be dug away or covered by a mound. A rope 4 m up is never in the way, and digging can't break it.
- **Why the village is past the rim:** the deck has no room left, and the snow outside the pit is never dug. Its rows are worked out from the pit's rim every time a pit is built, so it follows pit size presets.
- **How the bear knows the layer:** the pack keeps the best value per litre of any chip in it (`InventoryService.get_best_rate`), and the layer is the deepest one worth at most that. So a pack with even one chip of blue ice sells as blue ice to the bear (the money is still worked out from the whole pack's value). Tracking litres per layer in the pack was more exact but meant changing the carve result, the pack, the bucket and the save.
- **Museum:** the owl's museum is a building put up around the existing find board, as a child of the board. Finds are still paid when freed (the bonus), and the owl announces it, so no new state and no "carry it to the museum" step. A sell-to-the-owl step can come later if Avery wants finds to be carried back.
- **Alternatives:** bear walks over the ice (breaks when the pit is dug); village on a deck extension (eats dig area, mounds poke through it).

## 2026-12-08: 12 Tripo finds instead of 100, and how they fit the pit (Avery)
- **Decision:** generate 12 new finds (2 each in the top four layers, 1 each in the bottom three, plus one giant final find, the Sunken Cathedral) instead of the planned 69 + 5. The rest of the 100-find list stays as a plan (`FINDS_PLAN.md` in the project files).
- **Why:** each Tripo model costs about 115 credits (100 model, 10 texture, 5 PBR), not 1 as estimated, so 74 would have cost about 8,500.
- **Sizing:** every layer find is scaled so its ice block fits the layer (block height x `find_box_scale` + 2 x `find_gap` < thickness). That shrinks the frost dragon to 4.8 m and the narwhal to 3 m (its tusk points up and forward; Avery kept it). Final finds are flagged `is_final`, kept out of every pool and placed by the pit (its `final_finds` slot); the cathedral is modelled near life-size (60 m tall) for the later, bigger pit.
- **Stand-ins:** sphere stand-ins are now fitted by covering sampled surface points (greedy set cover), then filling the inside, up to 120 parts (128 for the cathedral), and every new find sets `cell_size` so the "visible model hugs the shape" check uses the ice grid's real tolerance. Thin or open meshes (dragon wings, crab legs) use a thickened surface; solid-looking ones with gaps (helmet) use a filled hull.
- **Rejected:** convex-hull stand-ins for the dragon and cathedral (ice between wings or towers would count as the find).

## 2026-12-07: The pit is an irregular circle, made by masking the square grid (Avery)
- **Decision:** the rim is a circle whose radius wobbles with three sine waves (`outline_radius` 19.4 m, `outline_wobble`), so the pit is 31 to 39 m across inside the same 40 x 40 m grid. Ice only exists inside the rim; outside is snowy ground (a ring mesh) and a rock wall that follows the rim down to bedrock. About one grid point of ice next to the rim can't be cut (rock skin), like the old square walls. Finds and mounds are only placed fully inside the rim. The shape is fixed by the config, not the seed, so saves and joining players always match.
- **How:** `PitOutline` precomputes the distance to the rim for every grid column once (cached, shared by worker snapshots). Untouched ice reads it (`PitVolume._original`), chunks fully inside the rim keep the old fast path, and the rim's surface chunks are meshed for real when a pit is made, since the flat sheet can't draw a curved edge. Pit build time is unchanged (about 3.5 s headless).
- **Alternatives:** a new round volume or polar grid (rewrites the carving, meshing and save code); a seed-random rim (the surroundings and the grid would rebuild with every pit, and old saves would no longer match).
- **Note:** the dig area is smaller (about 950 m² instead of 1,600 m²). Saves from the square pit still load; ice that was dug in the old corners stays as it was.

## 2026-12-07: Bigger camp deck (Avery: the board sat on top of the tent)
- **Decision:** the camp deck is 11 x 11 m (was 6 x 6). Tent and heater on the west half, find board along the north edge, shop table and sell crate on the east half, the bucket lift's crane at the east edge (`lift_from_camp` 6.4, 0; was `lift_position` 26.4, 20).
- **Why:** the find board (4 m tall, 31 slots) and the tent overlapped on the small deck.

## 2026-12-07: Co-op step 2: Steam lobbies through GodotSteam, test App ID 480 for now
- **Decision:** internet co-op uses Steam lobbies (friends-only, 4 players) and GodotSteam's `SteamMultiplayerPeer`, from the GodotSteam 4.24 GDExtension plugin (free, MIT, installed from the editor's AssetLib). Until Avery has a Steam App ID we use Valve's free test app 480 ("Spacewar"); the ID lives only in `data/steam_config.tres`.
- **Why:** Steam relays the connection, so nobody opens router ports, and invites go through the Steam overlay and friends list players already know. The plugin version doesn't need a custom Godot editor build.
- **How it plugs in:** `SteamLobby` (child of `Net`) handles Steam; `SteamBackend` only makes the peer, exactly like the ENet backend; `CoopService` and the late-join sync are unchanged. Our code calls the plugin by name, so the game still runs (Steam shows as unavailable) on a PC without the plugin, and tests use a fake Steam.
- **Lobby tag:** lobbies are tagged `game=permafrost_dig`, because every game using test app 480 shares one lobby space. Joining an untagged lobby is refused.
- **Not tested here:** the cloud test machine can't run Steam, so the real-Steam path is checked by Avery with two Steam accounts. The fake-Steam tests cover our side of the flow.
- **Rejected:** prebuilt GodotSteam editor builds (Avery would have to swap Godot editors); expressobits' separate steam-multiplayer-peer plugin (GodotSteam now ships its own).

## 2026-12-07: Cold cases come from the collection and pay a one-time reward
- **Decision:** 6 cold cases of 4 to 5 finds each (The Lost Expedition, Arctic Wildlife Census, The Lost Treasure, Ice Age Menagerie, Not From Around Here, The Deep City), from $2,500 to $3,000,000. A case closes when every one of its finds has been freed at least once, in any pit; the team gets the reward and a HUD message. The Pit menu (Tab) has a "Cases" tab showing each story, which finds are on the board (missing ones stay "???") and the reward.
- **Why:** Avery's roadmap: "collect about 5 items to close a case, as an achievement", with a Cases tab. The find board already remembers every find across pits, so cases are worked out from it instead of being saved separately. That can't get out of step with the board, and a case can only pay once: its last missing find is new only once, and loading a save never pays.
- **Kept out of cases (for now):** Mammoth Bone, Frozen Arctic Char, Giant Pine Cone and Triceratops Skull, so not every find is a case piece. New cases are a `.tres` in `data/cold_cases/`.
- **Alternatives:** cases as special finds that only spawn for an active case (needs a "pick a case" step and changes how pits are laid out); a trophy instead of money (no use yet; can be added next to the reward later).

## 2026-12-07: Rappel hooks are fast ladders you hang from the top
- **Decision:** the Rappel Hooks upgrade ($3,000) lets the team hang up to 4 ropes. Stand at an edge (the pit rim or a ledge you dug), look over it and press H: the rope hangs from a hook at your feet down to the floor below. Ropes are climbed like ladders (W / Space up, S down, nothing = hang on) but at 6 m/s instead of 2.6. E on a hook pulls the rope up. Ropes are saved with the pit and cleared for a new pit.
- **Why:** Avery asked for "rappel hooks / easier transportation to and from lower levels in the pit". Ladders are placed from the bottom and are slow; the tether only goes up, to camp. A rope placed from the top is the missing "get down quickly, and back up the same way" piece.
- **How:** a new `features/rappel/` system (`RappelService` state, `RappelView` draws, `RappelPlacer` finds the edge with down rays). The rope's climb zone is on the existing `ladder` physics layer with a `climb_speed` meta, so `PlayerController` needed only a speed lookup instead of a second climbing mode. The client measures the drop and sends it; the host checks ownership, the drop and the rope limit.
- **Alternatives:** a zipline between two points (needs aiming at a far anchor, more UI); a winch you ride down (the tether already does "up"); adding ropes to `MachineService` (already near the 300-line limit).

## 2026-12-07: Heat tools are a side branch, and melt water is cheap
- **Decision:** the Hair Dryer ($1,500) and Heat Gun ($30,000, needs the hair dryer) melt a smooth, round hole (roughness 0) very quickly and barely hurt finds (`specimen_impact` 0.1 / 0.2). Melt water is worth 20% of the same ice (`water_value_ratio`), and it only goes in the pack if the team owns the **Water Canister** ($2,000, needs the hair dryer); without it the water drains away and a full pack doesn't stop melting. They cut ice up to tier 4 (Glacier Ice) and tier 6 (Ancient Blue Ice). With 11 tools the tool bar uses smaller text, and only slots 1-9 have number keys (the wheel or Q reaches the rest).
- **Why:** Avery wanted heat tools that "melt ice gently instead of chipping it". Making them a cheap money-maker would replace the whole tool ladder, so they are the safe, fast way to clear ice next to a find, not the way to earn. The canister gives a small reason to come back to them for income.
- **How they fit:** heat tools are not steps on the ladder. They have their own "Heat tools" row in the tech tree, sit at the end of the tool bar, are never auto-equipped after buying something, and never appear in "you need a ..." hints (`ToolCatalog.get_ladder()` / `get_heat_tools()`). Every chip they make carries `CarveOp.melt`, so every PC shows steam and a soft hiss instead of flying chips.
- **Alternatives:** a heat tool that slowly melts any layer (would skip the ladder's hardness gates); a water tank to fill and empty at camp (more UI for little play); heat that spreads over time (not deterministic per op, harder to sync).

## 2026-12-07: First batch of new finds (31 in all, goal 100+)
- **Decision:** 19 new finds as placeholder models built from simple shapes, like the existing ones, so they cost nothing and can be swapped for real models later (same scene path). Every layer's pool grew, and the mounds can now hold small finds too:

  | Layer | New finds |
  |---|---|
  | Fresh Snowpack (and mounds) | Lost Mitten, Explorer's Tin Can, Old Snow Boot, Giant Pine Cone |
  | Firn | Arctic Hare, Explorer's Lantern, Walrus Tusk, Old Wooden Sled |
  | Glacier Ice | Snowy Owl, Seal Pup, Brass Telescope |
  | Blue Ice | Giant Beaver, Cave Bear Skull |
  | Ancient Blue Ice | Glyptodon, Carved Totem (deep city) |
  | Black Ice | Iron Meteorite, Stone Door of the Deep City |
  | Primordial Ice | Golden Idol (deep city), Sea Serpent Skeleton |

- **Kept:** two finds per layer per pit, so each new pit shows a different mix; more kinds means more pits to fill the board.
- **Fixed on the way:** the satellite, longship and mammoth models stuck out of the space the pit gives them. Their sizes and positions were adjusted, and `tests/specimen/test_find_catalog.gd` now checks every find fits and is buried somewhere.

## 2026-12-07: Cut ice clears up near a find; leftover see-through spots not reproduced
- **Decision:** the ice shader fades the frost on cut ice where a find (or anything solid) is less than `clear_near_depth` (0.4 m) behind it, so the last bit of ice over a find turns see-through as you chip it away (Avery: "more transparent as it is being chipped away"). Everywhere else cuts stay frosty (B-007).
- **See-through spots:** a rough trench (big brush, then 500 mixed sideways chips) was checked from inside with a front/back-face render (no visible back faces) and with rays over the trench and rim (no cracks); the ray check is now a test. One known look limit remains: ice behind other ice is not shown through it (the shader can only see the solid things behind, not other ice), so looking through a thin blade of ice shows what lies beyond it. If Avery still sees spots, a screenshot with F3 open will tell which it is.

## 2026-12-07: A collection of finds across pits, shown on a board at camp (Avery)
- **Decision:** new system `features/collection/`: `CollectionService` records each kind of find ever freed (times, best condition), saved with the pit and sent to joining players. A freed find is hidden in the ice and a copy of its model flies onto `FindBoard` at camp, with a slot per kind of find ("?" until found).
- **Why:** Avery wants to see everything they have found. Cold cases (collect about 5 items to close a case) will build on the same records.
- **Note:** the collection lives in the pit save, so "New pit" keeps it; deleting the save clears it.

## 2026-12-07: The single-block levels are removed; the open pit is the whole game (Avery)
- **Decision:** deleted `levels/dig_site.*`, the progression system (level order, unlocks, compendium, `data/progression.tres`), the Dig menu, `IceBlock`, and the levels/pit switch. The game starts in `levels/pit_site.tscn`. Tests that used the old level now use the pit (co-op, climbing, Get unstuck); the old level-only tests are gone, and so is the "2 to 3 upgrades per level" pacing model (pit pacing still needs a playtest).
- **Kept:** the ice engine (`IceVolume`, mesher, brushes) that the pit is built on, old save migrations (pure functions), and the `slot_*.save` files on disk (no longer read).
- **Note:** co-op PR 5 (Steam) was written against the old level and will need a small merge.

## 2026-12-07: Mounds are drift-like height fields, not ellipsoids (Avery: "a little bit round")
- **Decision:** a mound is a height above the flat surface: a smootherstep profile (soft top, soft foot) inside an outline that wobbles with three sine waves, plus gentle ripples. Wider and a bit taller (2.2 to 3.2 m across, 1.0 to 1.4 m high, 6 to 12 m from camp). The wobble comes from a hash of the mound's box, so the box alone still describes the mound (nothing new to save or send).
- **Why:** reads as a snow drift instead of a ball; a height field is cheap and easy to keep inside its box and over its find (tests check both).
- **Cost:** a new pit builds in about 3 s instead of 2 s (bigger mounds); the loading screen covers it.

## 2026-12-07: Loading screen: a short wait before a new pit, a forced redraw during a loaded one
- **Decision:** a new pit is announced with `PitService.pit_loading`, and the host builds it 2 frames later (`LOADING_FRAMES`), so the loading screen has drawn before the 2 s build stalls the game. Loading a save stays synchronous (the ice must load right after the pit is built), so the level shows the screen and waits 2 frames before it loads. After the build the screen stays up until the nearest 400 chunks are meshed (about 1.5 s) or 6 s pass; the rest mesh in the background as before. `host_start_pit` (tests, `pit_seed` cheat) builds at once and cancels a waiting new pit.
- **Why:** the build runs in one frame, and Godot draws Control changes a frame late, so a screen shown in the same frame never appears.
- **Rejected:** spreading the build over many frames (the save loader and tests rely on the pit being built when `pit_started` returns), and a separate loading scene (the pit is built inside the level, not while the scene loads).
- **Look:** a block of ice melting into a puddle (Avery asked for it), drawn with shapes in `melting_block.gd`.

## 2026-12-07: More stand-in spheres for big or spiky finds
- **Decision:** the penguin pair, Triceratops skull and UFO use 64 to 110 hidden spheres (bone, fish, fox use about 40). The "model hugs its shape" test now allows 2 ice cells of difference (at least 2 cm), since the ice grid can't show anything finer; the collision-parts cap in that test is 128.
- **Why:** horns, the frill, flippers and the saucer's thin rim need many small spheres. Setup still takes about 0.2 to 0.3 s per level load (measured in `test_setup_is_quick`).
- **Also:** skull and penguins are turned 90 degrees so their long side faces the player; the UFO and skull sit at mid-height in their blocks (`position_in_block.y` 0.5) so they fit without changing block sizes or prices.

## 2026-12-07: Pit round 2: bigger pit, 7 layers, one tool per layer (Avery asked for more content)
- **Decision:** 40 x 40 m, 23.5 m deep, 7 layers. Each layer needs the next tool:

  | Layer | Thickness | Tool needed | Value per litre | Finds come from |
  |---|---|---|---|---|
  | Fresh Snowpack | 2.5 m | Toothpick | x1 | bone, fish, fox |
  | Firn | 3 m | Chisel | x2 | fox, fish, leprechaun, bone |
  | Glacier Ice | 3 m | Ice Pick | x4 | penguins, chest, leprechaun |
  | Blue Ice | 3.5 m | Steel Pickaxe | x7 | sabre-tooth, skull, chest, penguins |
  | Ancient Blue Ice | 3.5 m | Power Chisel | x12 | satellite, skull, sabre-tooth |
  | Black Ice | 4 m | Jackhammer | x20 | longship, mammoth, satellite |
  | Primordial Ice | 4 m | Thermal Drill | x35 | UFO, mammoth, longship |

  Two finds per layer plus one in each of 3 mounds = 17 finds. The Plasma Cutter is not required anywhere; it is just faster.
- **Why:** Avery likes the tool progression so far and wants harder ice deeper. One layer per tool step makes each purchase open new ground. Value per litre grows roughly like tool prices so deeper digging pays for the next tool.
- **Open:** pacing (how long each layer takes and whether the money keeps up) needs a playtest. Only 12 kinds of finds exist, so some repeat across layers.

## 2026-12-07: A new or loaded pit meshes its buried ice in the background
- **Decision:** `PitMeshQueue` keeps chips first and meshes everything else a few chunks at a time (one per worker thread), nearest the camp first. A new pit with 17 finds opens in about 3 s (hollowing out the finds); the ice around far finds appears over the next seconds.
- **Why:** waiting for every chunk took 6 to 7 s more with the bigger pit. Buried finds are far below where anyone is digging at first.
- **Rejected for now:** hollowing finds only when you dig near them. It would cut the 3 s too, but the big finds (UFO 0.6 s) would then cause a hitch while digging.

## 2026-12-07: Mounds with starter finds (Avery)
- **Decision:** 3 raised mounds 5 to 10 m from camp (0.9 to 1.2 m high), each with a bone or a fish inside. Placed from the pit seed; added as ice when the pit is made, so they are saved like any other dug ice. Mound ice is above the flat surface, so any tool cuts it.
- **Why:** lets a new player learn careful extraction on something small before digging down.

## 2026-12-07: Find Scanner is local-only; rescue tether moves only you
- **Decision:** the scanner (R, 3 shop levels: 8 m, 16 m, whole pit) draws a glow over finds for the player who scanned; nothing is sent to other players. The tether (T, $2,500) pulls the local player straight up (through overhangs) and onto the deck.
- **Why:** neither changes game state, and player movement is already each player's own (synced by the player node).
- **Later:** rappel hooks (roadmap). The scanner could show finds on a map or ping a direction.

## 2026-12-07: Open pit prototype runs next to the levels mode (Avery)
- **Decision:** the open pit is its own scene (`levels/pit_site.tscn`), reached from the Dig menu ("Try the open pit (prototype)") or the console (`pit`). The 12-level mode stays as it is and is reached back with "Back to the single-block levels" or `levels`.
- **Why:** Avery wants to trial the pit before committing. Keeping both lets them compare, and nothing in the levels mode had to change behaviour. If the pit wins, the levels mode is retired in a later change with its own entry here.
- **Design answers (Avery):** fixed endpoint (bedrock), finds randomized each game but standard by layer (small and common at the top, rare and big deeper), deeper ice needs better tools, finds keep careful extraction and condition, one big end-goal rumor (an ancient civilization) plus letters pointing to the next layer, camp on an undiggable island. Rappel hooks and a tether are later upgrades (GAME_DESIGN roadmap).
- **Trial scope:** 30 x 30 m pit, 3 layers (3 m, 3 m, 4 m), 6 finds, ladder, bucket lift, compactor.
- **Co-op:** only one mode at a time; switching is refused during co-op.

## 2026-12-07: Pit ice is a sparse chunked grid at 6 cm cells
- **Decision:** `PitVolume` stores only changed 16-cell chunks; untouched ones are computed from the flat surface, fully dug ones are an empty "all air" marker. Each carve works on a dense copy of just the region it touches (`PitRegion`), so the block's mesher and loose-piece code are reused.
- **Why:** a dense 30 x 30 x 10 m grid at 6 cm is 14.6 million points (about 60 MB) and slow to save. Sparse storage grows with what you dug: a 108 m³ dig measured 4.9 MB in memory and a 381 KB save.
- **Cell size:** 6 cm (block levels use 2 to 4 cm). Finer cells would make the pit 2 to 4 times heavier; finds still look detailed because they are real models, the ice only wraps them.
- **Measured** (cloud dev machine, 4 cores, headless): building a new pit with 6 hollowed finds about 1 to 3 s; chip cost on the main thread: toothpick about 1.5 ms, ice pick about 2 ms, jackhammer about 7 ms, plasma cutter about 20 ms; worst frame while jackhammering about 12 ms; player physics step walking in a dug trench about 2 ms median.
- **Speedups used:** native row slices for copying regions in and out, 4x4x4 block checks so cuts skip empty space and fill solid insides without noise (`PitCutShape`), skipping worker meshing for regions that are all ice or all air, one flat sheet for every untouched chunk.
- **Next if needed:** the plasma cutter is the slowest chip (about a third of it is the loose-piece search). Options: run loose-piece search on a worker, or move `PitCutShape.cut` to C++.

## 2026-12-07: Hardness by layer, with a soft zone around finds
- **Decision:** each chip carries the tool tier. Ice in a layer whose `min_tool_tier` is higher is not cut, except inside a box around each find (`find_soft_margin`, 35 cm), where any tool works.
- **Why:** "better tools to go deeper" without breaking careful extraction: the gentle small tools must still work right next to a deep find.
- **Rejected:** slowing chips in hard ice instead of refusing them (less clear to the player for a first trial).

## 2026-12-07: The pack tracks value, not only litres
- **Decision:** `InventoryService` keeps litres and value-weighted litres. Deeper ice adds more value per litre (layer `value_multiplier`); selling pays the value. The compactor reduces litres but keeps value.
- **Why:** deeper ice should pay more without a second kind of item in the pack.
- **Known limit:** which ice is already compacted is not saved (after loading, everything in the pack counts as loose once more). Acceptable for the trial.

## 2026-12-07: Separate save file for the open pit
- **Decision:** the pit saves to `pit_1.save`; the levels mode keeps `slot_1.save`. Each mode refuses the other's file. The pit save holds the seed (finds are rebuilt from it), the changed ice chunks, machines and letters.
- **Why:** trying the pit must not touch Avery's levels progress.

## 2026-12-07: Co-op step 1: LAN with ENet, joining sends the save sections
- **Decision:** co-op works over the local network first (Godot's ENet, port 24580), from the Dig menu's Co-op tab. A joining player gets the host's whole dig as the same sections a save file has, so there is one format to maintain and every service already knows how to load it.
- **Why:** lets Avery test co-op now with two windows on one PC, without Steam accounts or an App ID. The Steam backend later only replaces how PCs connect (`NetBackend`); the game code stays the same.
- **Measured:** a dug-out mammoth sync is about 100 KB and loads in well under a second on one machine. Tested by `tools/lan_test.sh`.
- **Rules:** only the host saves. A client's own save is untouched; leaving reloads it.
- **Next:** Steam lobbies (needs Avery's Steam App ID and the GodotSteam plugin), swing animations for friends, player names.

## 2026-12-07: Real find models keep hidden sphere stand-ins for gameplay
- **Decision:** a find with a real model (.glb) shows the model, but its shape (ice hollowing, exposure points, damage, collision) comes only from simple spheres under a hidden `ShapeParts` node. The bone, fish and fox each use 38 to 40 spheres.
- **Why:** the ice, exposure and damage code needs a fast distance function, and B-006 showed detailed collision makes touching a find slow. Spheres are exact for the distance function and the cheapest collision shape.
- **How the spheres were made:** a one-off script voxelised each model (6 to 8 mm), filled the inside, and greedily placed the largest spheres that fit until about 92 to 95 % of the volume was covered. Most of the visible surface is within 1 to 2 cm of the spheres (checked by `tests/specimen/test_real_models.gd`); thin fins and fur tips are left out and stay in the ice until it is chipped away. Spheres can be moved by hand in the scene if a spot feels wrong.
- **Models:** Tripo Smart Mesh (6.5k to 9k triangles, 1024 px PBR textures, about 1.4 MB each), decompressed because Godot 4.7.2 cannot import meshopt-compressed glTF. See `docs/CREDITS.md`.
- **Rejected:** convex hulls or trimesh collision of the model (slow, B-006); capsules (fewer parts but harder to fit to a curled fox automatically).

## 2026-12-07: Two ice collision shapes: detailed for tools, coarse for walking (BUGS B-006)
- **Decision:** each ice chunk has its normal collision (layer `ice`) that tool raycasts use, so aiming stays exact next to a find, plus a coarse one (layer `ice_walk`, built from every 2nd grid point) that players collide with.
- **Why:** walking against the detailed surface cost 3 to 6 ms per move once a find was dug out. The coarse one is about 4x fewer triangles and 2 to 3x cheaper. Players can't feel a few centimetres of difference.
- **Trade-off:** ice thinner than about 2 grid cells may have gaps in the walk collision, so you might step through a very thin sliver. Fine for now.
- **Rejected:** switching to Jolt physics (built into Godot). It was faster in open space but much slower against the dug-out ice (30 to 100 ms per step) and let the player pass through it.

## 2026-12-06: 12 levels and 2 to 3 upgrades per level (Avery, playtest 2)
- **Lineup (Avery picked "about 12 levels, bone first"):** Mammoth Bone, Frozen Arctic Char, Arctic Fox, Penguin Pair, Treasure Chest, Sabre-Tooth Cat, Triceratops Skull (new), Crashed Satellite, Leprechaun, Viking Longship (new), Woolly Mammoth, UFO. Finds get bigger and more detailed as you go, so big tools clear bulk ice and precise tools are needed near the find.
- **Pacing rule:** each level should pay for 2 to 3 upgrades. Checked by `tests/economy/test_pacing.gd`, a simple player model (mine 60 % of the ice, free the find at 70 % condition, buy the cheapest affordable upgrade). It prints what gets bought on each level. Change a price, bonus or multiplier, then run it.
- **Ice value per level:** x1 (bone) up to x25 (UFO), x50 for the leprechaun's gold-flecked ice. Bonuses $150 (bone) to $3M (UFO). Prices climb from $35 (spoon) to $2.5M (plasma cutter).
- **New upgrade lines** so there are enough steps: Steady Hands 1-3 (smaller damaging core per hit), Long Arms 1-2 (+30 cm reach), Servo Gloves (swing speed 4), Ice Baron (sell price 4). 27 upgrades in total.
- **Saves:** levels are now saved by find id (`current_id`), not by position, so adding levels never moves you. Levels before the furthest find you freed are open, so older saves can play the new bone and fish.
- **Later:** the laser (slicing off chunks) and other futuristic precision tools go above the plasma cutter; they show in the shop's tech tree as "coming later".

## 2026-12-06: Tool ladder replaces chip-size upgrades (Avery, playtest 2)
- **Decision:** every player starts with a really tiny **Toothpick**. Bigger tools are bought in the shop, each needing the one before: Spoon $35, Chisel $150, Ice Pick $500, Steel Pickaxe $3k, Power Chisel $15k, Jackhammer $80k, Thermal Drill $400k, Plasma Cutter $2M. You keep every tool you bought and switch with the mouse wheel, Q or number keys 1-9, so the toothpick stays useful for the crevices next to a find. The old right-click "gentle chip" is gone; the toothpick does that job.
- **How:** tools are `data/tools/*.tres` with a `tier`; each paid tool has a shop upgrade (`data/upgrades/tool_*.tres`) with `unlocks_tool`. `UpgradeService.owns_tool()` is the single answer to "can we use it", and the host refuses carves with tools the team doesn't own. Old Sharpened Pick / Steel Pickaxe / ... size upgrades were removed; save schema 3 gives older saves the tools up to the Ice Pick (they had it for free) and maps old size upgrades to the matching tools.
- **Numbers:** measured with `tools/bench_tools.gd` (litres per swing digging into a block): toothpick 0.08 L, spoon 0.26 L, chisel 0.6 L, ice pick 1.3 L, steel pickaxe 2.5 L, power chisel 4 L. Spoon is affordable after about 5 minutes of toothpick. Power tools hit the find harder (`specimen_impact` 1.5 to 3), so precise tools matter near the find.
- **Tiny chips on coarse blocks:** a chip smaller than the ice grid can't show, so chips are at least 0.75 cells (`ice_config.tres` `min_chip_radius_cells`). On the UFO's 10 cm grid the toothpick cuts like a 7.5 cm tool.
- **Ice value:** base price halved, $1.00 to $0.50 per litre (Avery: "ice is a little bit too valuable"). Level multipliers and find bonuses unchanged for now; the per-level target is 2 to 3 upgrades.
- **Rejected:** keeping one tool and stacking size upgrades (the toothpick would grow too, and there would be no small tool for detail work).

## 2026-12-06: Visuals pass (Avery: "better visuals overall")
- **Ice:** the view through the ice is darkened and tinted by how thick the ice is (Beer-Lambert absorption from the depth buffer), so a find deep inside reads as a dark blue shape and gets clearer as you dig. Small bubbles and hairline cracks are drawn inside with parallax. Fresh cuts stay frosty white.
- **Scene:** snow ground with a noise normal map, ring of mountains, research camp (tent, glowing heater with warm light), flags, snow drifts, falling snow, signs over the crate and shop. All built from simple shapes so they can be swapped for real models later without code changes.
- **Lighting:** warmer, stronger sun with longer shadow distance, AgX tonemap, SSAO, light glow, thinner fog.
- **Checked only in Godot's Compatibility renderer** (the cloud machine has no GPU). The game uses Forward+, which supports all of this and should look at least as good; Avery's screenshots are the real check.
- **Not yet:** real 3D models, textures for finds, sound pass, find appearance changing with condition (roadmap).

## 2026-12-06: Content pass: 8 finds, level order, compendium, upgrade ladder
- **Lineup (Avery picked):** Arctic Fox, Penguin Pair, Pirate's Treasure Chest, Sabre-Tooth Cat, Crashed Satellite, Leprechaun, Woolly Mammoth, UFO. Fixed order in `data/progression.tres`; each unlocks when the previous is freed; finished ones can be replayed from the Dig menu.
- **After freeing** you keep mining the leftover ice for cash; **Next dig** is a button in the Dig menu (Tab). Avery's request.
- **Economy scale:** each find's ice sells for more (`ice_price_multiplier` x1 fox ... x25 leprechaun, x10 UFO) and bonuses grow ($1,500 fox to $3,000,000 UFO), so later upgrades can cost hundreds of thousands to millions as Avery wants. Upgrade ladder: chip size (Sharpened Pick $400 to Plasma Cutter $2M), swing speed (3 tiers), sell price (3 tiers), pack (6 tiers).
- **Bigger blocks use bigger ice cells** (`cell_size` per find: 4 cm fox to 10 cm UFO) so building and carving stay fast (biggest block builds in about 1 s). Downside: the starter pick's 9 cm chip is coarse on the biggest blocks, which is fine because players arrive there with bigger tools.
- **Gentle chip (right click):** the tool's base chip size, ignoring size upgrades. Big upgrades would otherwise make careful work next to the find impossible (the "bulk vs detail" idea in the design doc). Replaceable later by dedicated precision tools.
- **Specimen cavity is carved part by part** (one box per primitive) instead of one huge box; the mammoth would otherwise take several seconds to build.
- **Shop shows only the next step** of each upgrade line (plus an "Owned" list) so it stays short.
- **Known gap:** tall blocks (mammoth 3.6 m) need the player to dig steps to reach the top; scaffolding or a ladder may be needed after playtesting. Placeholder models are simple shapes until the visuals pass.

## 2026-12-06: Playtest tune-up #1 (Avery)
- **Loose ice:** a piece of ice counts as "loose" if, within a small box around the hit (chip reach + 3 cells), it is not connected (through the 6 direct grid neighbours) to anything outside the box. Loose pieces up to `loose_piece_max_litres` (3 L) are removed and their litres go into the pack. Bigger free pieces stay: later a laser tool can cut big chunks that the player breaks up. Cost: about 1 ms extra per hit (main thread, measured with `tools/soak_ice.gd`). Runs identically on every PC, so it stays multiplayer-safe.
- **Specimen damage:** only the core of a chip (`damage_core_ratio` = 30 % of the radius) damages a specimen. It is a tool stat so a future precision tool or upgrade can shrink it. Damage per hit unchanged (Avery).
- **Low-condition warning** at 10 % (data: `low_condition_warning_percent`), a message to everyone plus a red HUD value.
- **Pack upgrades:** 3 tiers, each x2 capacity ($250 / $750 / $2,000), each needs the previous one.
- **Rejected:** lowering damage per hit (Avery: not now); a proximity warning glow (Avery: only warn at 10 %).

## 2026-12-06: Own small test runner instead of GUT / gdUnit4
- **Decision:** `tests/run_tests.gd` + `tests/test_case.gd` (about 100 lines total).
- **Why:** no plugin to keep in step with Godot updates; one command, exit code for CI.
- **Revisit if:** we need mocking, parameterised tests or editor integration. GUT is the likely switch.

## 2026-12-06: Cross-service host calls are named `host_*`
- **Decision:** when one service's `_apply_*` must change another service's state, it calls a `host_*` method (asserts host, broadcasts its own result). See ARCHITECTURE section 3.
- **Why:** keeps "one place changes each value" without letting clients call those methods.

## 2026-12-06: Ice backend: custom SDF grid + surface nets in GDScript, meshing on worker threads
- **Decision:** our own code (`features/ice/`), not the Voxel Tools plugin.
- **Measured** (`tools/bench_ice.gd`, 1.5 m block, 4 cm cells, 8-cell chunks, cloud dev machine, 4 cores):
  - Carve data update (main thread): 0.6 ms (starter pick) to 1.2 ms (Sharpened Pick), 3 ms for a 20 cm brush.
  - Re-mesh of touched chunks: 6 ms (8.6 chunks) for the starter pick, 11 ms (15 chunks) with the upgrade, 17 ms for a 20 cm brush. This runs on worker threads, so the frame itself only pays for the carve plus swapping finished meshes in.
  - Full block mesh at load: about 140 ms.
- **Why:** meets the "< 8 ms per hit on the main thread" target today, zero dependencies, deterministic (same CarveOp = same ice on every PC, unit-tested), and every line is ours to debug.
- **Rejected for now:** Voxel Tools (Zylann). Powerful, but it is a large native dependency that must be rebuilt or re-downloaded for every Godot update (we plan to follow updates), and Milestone 1 only needs one small block. This was a desk comparison, not a hands-on benchmark of Voxel Tools.
- **Escape hatch:** if bigger tools or the 6 m mammoth block get too slow, move `IceMesher.build_chunk` to C++ (GDExtension) or a compute shader behind the same signature, or switch big blocks to larger cells.

## 2026-12-06: Chipped ice goes into a pack, sold at a crate (Avery, design Q1)
- **Decision:** each hit adds litres to your pack (60 L to start). Full pack = can't chip until you walk to the sell crate. $1 per litre.
- **Why:** gives a rhythm (dig, haul, sell, shop) and a natural upgrade target (pack size) later.

## 2026-12-06: Player-hosted co-op via Steam lobbies
- **Decision:** one player hosts; friends join through Steam (GodotSteam + SteamMultiplayerPeer). Offline peer for single-player, ENet for local testing.
- **Why:** free, standard for 4-player co-op, no router setup for players.
- **Rejected:** dedicated servers (ongoing cost, not needed for co-op).

## 2026-12-06: GDScript, standard Godot 4.7.2 build
- **Why:** Godot's built-in language, nothing extra to install, fastest iteration. Performance-critical pieces (ice meshing) may move to C++ GDExtension later behind the same interface.
