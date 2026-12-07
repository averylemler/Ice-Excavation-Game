# Decisions log

One entry per technical or design decision: what, why, alternatives considered. Newest first.

## 2026-12-07: Co-op step 2: Steam lobbies through GodotSteam, test App ID 480 for now
- **Decision:** internet co-op uses Steam lobbies (friends-only, 4 players) and GodotSteam's `SteamMultiplayerPeer`, from the GodotSteam 4.24 GDExtension plugin (free, MIT, installed from the editor's AssetLib). Until Avery has a Steam App ID we use Valve's free test app 480 ("Spacewar"); the ID lives only in `data/steam_config.tres`.
- **Why:** Steam relays the connection, so nobody opens router ports, and invites go through the Steam overlay and friends list players already know. The plugin version doesn't need a custom Godot editor build.
- **How it plugs in:** `SteamLobby` (child of `Net`) handles Steam; `SteamBackend` only makes the peer, exactly like the ENet backend; `CoopService` and the late-join sync are unchanged. Our code calls the plugin by name, so the game still runs (Steam shows as unavailable) on a PC without the plugin, and tests use a fake Steam.
- **Lobby tag:** lobbies are tagged `game=permafrost_dig`, because every game using test app 480 shares one lobby space. Joining an untagged lobby is refused.
- **Not tested here:** the cloud test machine can't run Steam, so the real-Steam path is checked by Avery with two Steam accounts. The fake-Steam tests cover our side of the flow.
- **Rejected:** prebuilt GodotSteam editor builds (Avery would have to swap Godot editors); expressobits' separate steam-multiplayer-peer plugin (GodotSteam now ships its own).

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

