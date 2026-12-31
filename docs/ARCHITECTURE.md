# Technical Architecture

> Engine: **Godot 4.7.2** (standard build, not the .NET build) · Language: **GDScript** (Godot's built-in default, nothing extra to install)
> Status: Draft v0.1 (2026-12-06). This is a living document. **Any change that adds, moves or renames a system must update section 5 ("Where is X coded") in the same commit.**

---

## 0. Summary for Avery (non-programmer version)

- The game is split into **separate systems** (ice, tools, money, upgrades, player, networking, menus, saving). Each lives in its own folder and only talks to other systems in a few, documented ways. That is what keeps it from turning into spaghetti.
- **One source of truth.** All "real" game facts (how much money you have, what you own, what ice is left) are owned by one place: the host. Everything else just displays them. This is also what makes multiplayer possible later without rewriting.
- **Single-player is just multiplayer with one player.** From day 1 the game runs as "host with zero friends". When we add Steam, friends join the same code path.
- **Numbers live in data files, not code.** Tool sizes, prices, upgrade costs are editable files, so tuning doesn't risk breaking code.
- **Every system has a "how to debug it" section below,** plus in-game debug tools (an overlay and cheat commands) so bugs can be reproduced quickly.
- Section 5 is a **map of where every feature is coded**. When a bug shows up, start there.

---

## 1. Networking explained (plain language)

| Option | What it means | Cost | Fit for us |
|---|---|---|---|
| **Peer-to-peer / player-hosted** | One player's PC is the "host". It runs the real game; friends connect to it. If the host quits, the session ends. | Free | **Yes.** Standard for 4-player co-op (Moon Sweepers-style games do this) |
| **Dedicated server** | We rent servers that run the game 24/7; players connect to them. | Monthly server bills, more ops work | No. Only needed for big competitive or persistent-world games |
| **Steam lobby** | Not a third option: it is the *matchmaking* layer. Steam handles "invite friend / join friend", and routes the connection through Steam's network so nobody needs to open router ports. | Free with Steam | **Yes, used together with player-hosting** |

**Our choice:** player-hosted, using Steam lobbies to find and connect friends. In Godot we'll use the **GodotSteam** plugin plus **SteamMultiplayerPeer**, which plugs Steam into Godot's built-in multiplayer system. For development we can test with Godot's built-in ENet (LAN/localhost) without Steam at all.

---

## 2. Core architecture rules

These rules are the anti-spaghetti contract. Code review (human or AI) should reject changes that break them.

1. **Feature folders.** Every system lives in `res://features/<system>/` with its scenes, scripts and a `README.md`. No system reaches into another system's private files.
2. **The host owns game state.** State that matters (wallet, inventory, upgrades, ice volume, specimen condition) is changed **only** on the host (peer id 1). In single-player you are the host.
3. **Request -> Apply -> Broadcast.** Every gameplay change follows the same three-step pattern (see section 3). No exceptions; this is what makes multiplayer "free" later.
4. **Call down, signal up.** A parent may call methods on its children. Children never call up into parents; they emit signals. Siblings talk through their parent or through a service.
5. **Few, named autoloads (global singletons).** Only the ones listed in section 4.1. No generic "EventBus" that everything shouts into.
6. **Data in Resources.** Tunable numbers live in `.tres` files under `res://data/`. Code reads them; code never hard-codes prices, sizes, or costs.
7. **UI is read-only.** UI listens to signals to display state and calls `request_*` methods to ask for changes. UI never edits state directly.
8. **Static typing everywhere.** Every variable, parameter and return value has a type. The project treats untyped code as an error.
9. **Small files.** Aim for < 300 lines per script. If it grows past that, split it and update the map.
10. **Documented.** Every script starts with a `##` doc comment saying what it is responsible for and what it must *not* do. Every public method has a `##` comment.

---

## 3. The Request -> Apply -> Broadcast pattern

Every change to game state goes through this path. Example: a player hits ice.

```
Player clicks
   │
   ▼
ToolUser (on the player, runs on that player's own PC)
   │  calls IceService.request_carve(hit_info)
   ▼
IceService.request_carve()           ← anyone may call
   │  if we are the host: call _apply_carve() directly
   │  else: send RPC to host (peer 1)
   ▼
IceService._apply_carve()  [HOST ONLY]
   │  validate (is the player in range? cooldown OK? tool owned?)
   │  carve the ice volume, measure litres removed
   │  credit litres to the player's pack (InventoryService)
   │  broadcast _on_carve_applied(op) to all clients via RPC
   ▼
All peers: IceVolume applies the same carve op → remeshes → emits signals
   ▼
UI / VFX / audio react to signals
```

Naming convention so this is easy to find in code:

| Prefix | Who calls it | Runs where |
|---|---|---|
| `request_*()` | Anyone (UI, player, tools) | Locally, then forwards to host |
| `_apply_*()` | Only `request_*` | Host only. The **only** place state changes |
| `_on_*_applied()` | RPC from host | Every peer. Updates local copies and emits signals |

**Host-to-host calls between services (`host_*`).** Sometimes one service's `_apply_*` needs another service to change its state, e.g. `IceService._apply_carve` must put litres in the pack, and `UpgradeService._apply_buy` must take money. Those calls go to methods named `host_*()` (`InventoryService.host_add_ice`, `EconomyService.host_try_spend`). Rules: `host_*` methods assert they run on the host, are only called from inside another `_apply_*` (or a cheat), and broadcast their own result. That keeps "only one place changes this value" true.

**How the broadcast is written.** Each service has a local `_on_*_applied(...)` that updates state and emits signals, plus a twin `_on_*_applied_remote(...)` RPC (`call_remote`). The host calls the local one directly, then the RPC so the other PCs do the same. In single-player the RPC simply goes nowhere.

**Debug tip:** if a value is wrong, put a breakpoint in the matching `_apply_*` function. It is the only place that value can change.

---

## 4. Project layout

```
res://
├─ project.godot
├─ CLAUDE.md                  ← rules for AI assistants working on the code (mirrors this doc)
├─ docs/                      ← GAME_DESIGN.md, ARCHITECTURE.md, MILESTONE_1.md, BUGS.md, DECISIONS.md
├─ addons/                    ← third-party plugins (GodotSteam, test framework). Never edit by hand
├─ autoload/                  ← the ONLY global singletons (section 4.1)
├─ core/                      ← small shared helpers with no game logic (math, constants, typed ids)
├─ data/                      ← tunable .tres files
│  ├─ tools/                  ← one ToolDefinition per tool
│  ├─ look/                   ← materials of models built in code (wear, grime, snow)
│  ├─ upgrades/               ← one UpgradeDefinition per upgrade
│  ├─ specimens/              ← one SpecimenDefinition per specimen
│  ├─ pit/                    ← open pit: PitConfig (layers), MachineConfig
│  ├─ rumors/                 ← one RumorLetter per letter
│  ├─ scanner/                ← ScannerConfig
│  ├─ settings/               ← SettingsConfig (graphics presets)
│  ├─ audio/                  ← AudioConfig, and one SoundDefinition per sound in sounds/
│  ├─ village/                ← VillageConfig (building pace, ice colours)
│  ├─ museum/                 ← MuseumConfig (halls, stands, labels)
│  ├─ expedition/             ← ExpeditionConfig and one ExpeditionSite per site (sky, fog, sun)
│  ├─ environments/           ← the five environments: looks, layouts, and new finds that are not in play yet
│  ├─ sawing/                 ← SawConfig (groove width, block search, scrap thickness, block price bonus)
│  ├─ tool_rack/              ← ToolRackConfig (sell-back share, where the rack stands)
│  ├─ speed_test/             ← SpeedTarget (the computer we aim for, limits)
│  ├─ survival/               ← SurvivalConfig (sleeping bag, when you may sleep, fades)
│  ├─ upgrades/pit/           ← upgrades only sold in the open pit (bucket lift, compactor)
│  ├─ tech_tree/              ← TechTreeConfig (the shop's 11 tech tree categories, card sizes)
│  ├─ building/               ← BuildingConfig (lampposts, hole covers, bridges, decor)
│  ├─ game_viewer/            ← GameViewerConfig (dev page: when a price or find counts as a gap)
│  ├─ upgrade_looks/          ← UpgradeLooksConfig (the props upgrades add to the world)
│  ├─ guide/                  ← GuideConfig, one GuideGoal per goal, one GuideHint per hint
│  ├─ upgrades/building/      ← the Building & Decor upgrades
│  ├─ balance/                ← scorecard: feel rules, play styles, guesses about players
│  └─ economy.tres            ← EconomyConfig (price per litre, etc.)
├─ features/
│  ├─ ice/
│  ├─ specimen/
│  ├─ tools/
│  ├─ inventory/
│  ├─ economy/
│  ├─ upgrades/
│  ├─ player/
│  ├─ networking/
│  ├─ pit/                    ← open pit prototype: sparse pit ice, layers, find layout
│  ├─ machines/               ← ladders, bucket lift, ice compactor
│  ├─ rumors/                 ← letters that lead to the next layer, the snowbird
│  ├─ scanner/                ← Find Scanner (R): finds glow through the ice
│  ├─ collection/             ← every find ever freed (when, which expedition, best quality)
│  ├─ rappel/                 ← rappel hooks: ropes hung over edges, climbed fast
│  ├─ cold_cases/             ← groups of finds that close a case for a reward
│  ├─ settings/               ← the player's own settings (volume, sensitivity, graphics)
│  ├─ village/                ← the polar bear's ice stand and Bearville, the small town it builds
│  ├─ blueprints/             ← paid blueprints of machines and belts, filled with ice until built
│  ├─ hearthstar/             ← the star in five pieces: which are found, its stand in the museum
│  ├─ museum/                 ← the owl curator's walk-in museum past the rim (stands for every find)
│  ├─ expedition/             ← expeditions: new site and giant find after each claim
│  ├─ environments/           ← the five environments' land, towns and lost cities (art, not in play yet)
│  ├─ caves/                  ← hidden caves and their chests
│  ├─ cave_ins/               ← cave-ins and support beams
│  ├─ cold/                   ← deep cold (warmth)
│  ├─ headlamp/               ← the player's lights deep in the pit
│  ├─ daynight/               ← the day and night cycle (clock, sky, lanterns)
│  ├─ sawing/                 ← saws cut drawn lines; the ice blocks they cut free
│  ├─ tool_rack/              ← the tool rack: store, sell back or delete tools
│  ├─ survival/               ← dying (cold nights, cave-ins), the game-over card, sleeping in the tent
│  ├─ building/               ← lampposts, hole covers, bridges and decor; light at night for machines
│  ├─ audio/                  ← every sound: listeners that turn events into sounds, loops, wind
│  ├─ guide/                  ← teaches new players: next goal, the bear that leads, first-time hints
│  ├─ upgrade_looks/          ← visible upgrades: props that appear when an upgrade is owned
│  ├─ balance/                ← balance scorecard: simulated players and feel rules (dev tool only)
│  ├─ speed_test/             ← dev tool: plays fixed places and measures the game's speed
│  ├─ save/
│  ├─ crash_reports/          ← notices a crash at the next start and writes a report
│  ├─ ui/
│  └─ debug/
├─ levels/                    ← title_screen.tscn (where the game starts) and pit_site.tscn (the open pit, the whole game)
├─ assets/                    ← models, textures, audio (no scripts); finds in assets/specimens/<find>/
└─ tests/                     ← automated tests, mirrors features/ layout
```

### 4.1 Autoloads (global singletons)

| Name | File | Responsibility |
|---|---|---|
| `Log` | `autoload/log.gd` | Categorised logging (`Log.info("ice", "...")`). Can turn categories on/off |
| `CrashReports` | `features/crash_reports/crash_reports.gd` | Notices at the start that the last session crashed and writes a report (exported games only). An autoload because it must run from the first moment until the last |
| `Net` | `features/networking/net.gd` | Who is host, peer list, start/join/leave session. Wraps Steam or ENet or offline. Owns `Net.steam` (a `SteamLobby` child node, not a separate autoload) |
| `GameSession` | `autoload/game_session.gd` | Holds references to the live services for the current dig (ice, specimen, inventory, economy, upgrades, pit, machines, rumors, collection, rappel, village, expedition, caves, cave-ins, robots, hopper, conveyor, line machines, blueprints, workers, milestones, day/night clock, saws and ice blocks, sleep, tool rack, building and night lights: `tool_rack` (ToolRackService), `building` (BuildingService), `lights` (NightLight)). Set when the level loads, cleared when it unloads |
| `SaveService` | `features/save/save_service.gd` | Save and load to disk (host only) |

Nothing else may be an autoload without updating this table.

### 4.2 Services vs nodes

- A **Service** (e.g. `EconomyService`) is a node that lives in the level scene under a `Services` node. It owns one slice of state, has the `request_/_apply_/_on_applied` methods, and emits signals. Services are reached via `GameSession.economy`, `GameSession.ice`, etc.
- A **Definition** (e.g. `ToolDefinition`) is a `Resource` holding static data. Read-only at runtime.
- A **State** object (e.g. `WalletState`) is a plain data class owned by one service. It knows how to `to_dict()` / `from_dict()` for saving and network snapshots.

---

## 5. "Where is X coded" map

> **Keep this updated.** Every commit that adds or moves a feature updates this table. Status: `planned` until the code lands, then `done`.

| Feature / behaviour | File(s) | Status |
|---|---|---|
| Logging | `autoload/log.gd` | done |
| Live services for the current dig | `autoload/game_session.gd` | done |
| Economy price check (tool prices climb steeply) | `tests/economy/test_pacing.gd` | done |
| Balance scorecard: simulated players, feel rules, verdicts (a dev tool, never runs in the game) | `features/balance/` (`balance_player.gd` plays, `balance_shop.gd` buys, `balance_crew.gd` bears and robots, `balance_judge.gd` verdicts), see its README | done |
| How hard each ice layer is to dig (smaller chips, slower saws) | `hardness` per layer in `data/pit/pit_config.tres`; used by `IceService._apply_carve` (`IceTerrain.chip_scale`) and `SawService.speed_at`; tests in `tests/pit/test_ice_hardness.gd` | done |
| Feel rules, play styles and guesses about players for the scorecard | `data/balance/rules/*.tres`, `data/balance/styles/*.tres`, `data/balance/balance_config.tres` | done |
| Running the scorecard, its page and history | `tools/balance_scorecard.sh`, `tools/balance/`; results in `docs/balance/` | done |
| Money text ("$1,234") | `core/format.gd` | done |
| Session start / join / host, player messages | `features/networking/net.gd` | done |
| Co-op: host / join / leave (LAN and Steam), sending the whole dig to a joining player | `features/coop/coop_service.gd` (node `Services/CoopService` in the level), cheats in `coop_cheats.gd` | done |
| Co-op tab in the Pit menu (addresses, Tailscale hint, version code) | `features/ui/menus/coop_tab.gd` | done |
| Co-op from the title screen (host a Large pit, or join by address once the pit is up) | `features/ui/title/title_screen.gd` (`_build_coop`), handed over by `PitLaunch.coop_request`, acted on by `CoopService._start_from_title`; saved pit size `SaveService.saved_pit_size()` | done |
| Same-version check for co-op (8-character code from tool and upgrade ids, save schema and layers; host refuses a different one) | `CoopService.content_fingerprint()`, `_rpc_request_sync(fingerprint)`, `_rpc_refuse` | done |
| Long ENet timeouts, so a friend loading the pit isn't dropped (BUGS B-019) | `ENetBackend.extend_timeout`, called from `Net._on_peer_connected` | done |
| Name tag ("Host" / "Friend") over other players | `PlayerController._add_name_tag()` | done |
| How to play co-op on two computers (same Wi-Fi or Tailscale) | `docs/COOP_TEST.md` | done |
| Which tool a friend is holding (synced) | `PlayerController.held_tool`, synced by `Sync` in `features/player/player.tscn` | done |
| Two-game co-op smoke test | `tools/lan_test.sh`, `tools/lan_test.gd`, `lan_test_steps.gd`; one-game tests in `tests/coop/` | done |
| Offline vs ENet vs Steam backend | `features/networking/backends/*.gd` (`steam_backend.gd` makes GodotSteam's `SteamMultiplayerPeer`) | done |
| Steam: start Steam, make/join lobbies, invite window, friends who are playing, `+connect_lobby` invites | `features/networking/steam/steam_lobby.gd` (`Net.steam`) | done, tested with a fake Steam; real Steam needs Avery's test |
| Steam App ID and lobby settings (480 = Valve's test app until we have our own) | `data/steam_config.tres` (`features/networking/steam/steam_config.gd`) | done |
| Fake Steam for tests | `tests/networking/fake_steam.gd`, `fake_steam_peer.gd`; tests in `tests/coop/test_coop_steam.gd` | done |
| Player movement and camera | `features/player/player_controller.gd`, `data/player_config.tres` | done |
| Crouch (hold Ctrl: lower eyes, shorter body, slow walk, no standing up into a ceiling; synced so friends see it) | `features/player/player_controller.gd` (`crouching`, `_update_crouch`), numbers in `data/player_config.tres` (Crouch), key in `project.godot` | done |
| Moving the player where ice is close (short steps, pushed out of what the body overlaps; `move_and_slide` everywhere else). Use `PlayerController.is_on_ground()`, not `is_on_floor()` | `features/player/ice_mover.gd`, used by `player_controller.gd` `_move()`; numbers in `data/player_config.tres` (Moving near ice); at most 3 physics steps per frame in `project.godot`; tests `tests/player/test_ice_mover.gd` | done |
| Walking up steps, climbing out of pits (hold Space at a ledge) | `features/player/ledge_climber.gd`, used by `player_controller.gd`; heights in `data/player_config.tres`. Tested on a staircase dug into the mammoth block (`tests/player/test_climbing.gd`) | done |
| Get unstuck (first button on the Pit menu's Pit tab, `unstuck` cheat) | `levels/pit_site.gd` `unstick_player()`, button in `features/ui/menus/pit_menu.gd` | done |
| Player input actions (keys) | `project.godot` Input Map, names in `core/input_actions.gd` | done |
| Physics layers | `project.godot` layer names, `core/physics_layers.gd` | done |
| "Press E" objects | `core/interactable.gd`, `features/player/interactor.gd` | done |
| Player spawn / despawn | `features/player/player_spawner.gd` | done |
| Aiming and swinging a tool, switching tools (wheel, Q, 1-9) | `features/tools/tool_user.gd` | done |
| Tool ladder (toothpick -> mining laser, 13 tools): which tools the team owns, ladder order (`rank`) vs hardness it cuts (`tier`) | `data/tools/*.tres` (`rank`, `tier`, `starts_owned`), shop upgrades `data/upgrades/tool_*.tres` (`unlocks_tool`), `UpgradeService.owns_tool()` / `get_owned_tools()` | done |
| Late tools keep part of each chip (`pack_share`, Steel Pickaxe 0.8 down to Mining Laser 0.25; early tools 1), rest lost as powder | `ToolDefinition.pack_share` in `data/tools/*.tres`; applied in `IceService._apply_carve` and `IceBlockService._apply_chip`; F3 Tool panel line; tests `tests/tools/test_pack_share.gd` | done |
| Host refuses unowned tools, smallest chip size on coarse blocks | `features/ice/ice_service.gd` (`_apply_carve`), `min_chip_radius_cells` in `data/ice_config.tres` | done |
| Tool hotbar at the bottom of the screen (icon slots, number keys, held tool's name) | `features/ui/hud/tool_bar.gd` (made by `hud.gd`), icons `assets/ui/icons/tool_<id>.png` | done |
| First-person tool models + swing animation | models built in code with `MeshForge`: `features/tools/tool_models.gd` picks from `hand_tool_models.gd`, `power_tool_models.gd`, `heat_tool_models.gd`; shown and animated by `tool_view.gd` (style from `ToolDefinition.motion`: stab, swing, power, saw); how each is held: `held_degrees`, `held_offset` in `data/tools/*.tres` | done |
| Tool stats (size, speed, ...) | `data/tools/*.tres`, class `features/tools/tool_definition.gd` | done |
| Beam tools (ice auger, steam lance, thermal lance, mining laser): the chip is a capsule `beam_length` long from the hit into the ice; damage checked along the whole beam | `beam_length` in `data/tools/*.tres`; `CarveOp.length` / `axis` / `entry_point()` (effects, hints and letters use the hit end) / `closest_on_axis()` / `axis_points()` (`features/ice/carve_op.gd`), shape in `features/ice/carve_brush.gd`, cut box in `features/pit/pit_cut_shape.gd` (`half_extent`), damage in `features/specimen/specimen.gd` (`penetration`); tests `tests/tools/test_late_tools.gd` | done |
| "Gentle / rough on finds" and "cuts down to ..." lines on tools in the tech tree | `ToolDefinition.find_safety()` (thresholds `data/tools_safety.tres`, class `features/tools/tool_safety_config.gd`), `features/ui/shop/tech_tree_view.gd` (`_tool_text`) | done |
| Tool bar scrolls with the held tool when there are more than 11 | `features/ui/hud/tool_bar.gd` (`MAX_SHOWN`) | done |
| Heat tools (hair dryer, heat gun, blowtorch, steam lance, thermal lance): smooth melt, never auto-equipped, own tech tree row; melt water kept only with the Water Canister | `melts` / `water_value_ratio` in `data/tools/hair_dryer.tres`, `heat_gun.tres`; water rule in `features/ice/ice_service.gd` (`_apply_carve`, `has_water_canister`); `data/upgrades/water_canister.tres` (stat `water_canister`); steam + hiss in `features/ice/ice_debris.gd`; tests `tests/tools/test_heat_tools.gd` | done |
| **Saw lines and ice blocks** (section 6.30, Avery 2026-12-19) | | |
| Saws (hand saw, chainsaw) draw a line instead of chipping: hold the tool button and drag across the ice, let go, the saw works along it at `saw_speed`, then cuts | line drawing, preview ribbon, progress `features/sawing/saw_drawer.gd` (on the local player, made by `levels/pit_site_sawing.gd`); `ToolDefinition.saw_depth` / `saw_speed` / `cuts_lines()` in `data/tools/hand_saw.tres`, `chainsaw.tres`; `ToolUser` doesn't chip with saws (`tool_user.gd` `_process`) | done |
| Host check and cut of a saw line, on every PC the same | `features/sawing/saw_service.gd` (`request_saw_line` -> `_apply_saw_line` -> `_on_saw_applied`), line math `saw_line.gd` (`simplify`, `into_from`, `bottom_of`, `slots`), groove shape `features/ice/saw_slot.gd` (`SawSlot`) | done |
| Grooves cut into the pit, and the blocks they set free (walled in by grooves down to the cut's bottom, "levered off" there; not near finds, rock or too-hard ice) | `PitTerrain.saw_line()`, `PitVolume.cut_shape()` / `store_region()`, `features/pit/pit_block_finder.gd` (`PitBlockFinder.take`), `PitCutShape.for_box()`; piece copy `features/ice/ice_pieces.gd` | done |
| Ice blocks: their grid, splitting after a cut or chip, dropping onto what is below, pick up (E) when the pack has room, chip with any tool, save section `ice_blocks` | `features/sawing/ice_block_service.gd` (`GameSession.blocks`), `ice_block.gd`, `ice_block_grid.gd`; drawn by `ice_block_view.gd`; chips routed by `ToolUser._swing` (meta `ice_block_id`) | done |
| Saw numbers (groove width, dip and end snap distances, how far to look for blocks, scrap thickness, sawn blocks sell for 1.25x) | `data/sawing/saw_config.tres` (class `features/sawing/saw_config.gd`) | done |
| Saw grid cuts (Avery 2026-12-20): one floor for every cut (median of the drawn line, B-042), line ends stretched to a nearby groove, scraps swept up, freed blocks straight into the pack (the rest stay for E) | `SawLine.surface_of` / `flatten` / `snap_ends` (`features/sawing/saw_line.gd`), `SawService._line_data` / `_credit`; scraps `features/pit/pit_sliver_sweep.gd` (from `PitBlockFinder.take`); `IceBlockService.host_collect`; dropping `features/sawing/ice_block_settler.gd`; tests `tests/sawing/test_saw_grid.gd` | done |
| Finds hurt by a saw groove (damage checked over the whole groove) | `CarveOp.sweep` / `axis_points()`, sent through `IceService.announce_carve()` by `SawService` | done |
| Saw debug panel, cheats, screenshots, tests | F3 "Saw"; cheats `saw_square`, `saw_split`, `blocks_list` in `features/sawing/saw_cheats.gd`; `tools/saw_shots.gd`; `tests/sawing/test_sawing.gd` | done |
| **Tool rack** (section 6.31, Avery 2026-12-20) | | |
| Take tools off the hotbar: hang them on the tool rack beside the shop (team-wide, saved), sell them back for half the shop price, or delete them; starter tools can only be stored, the hotbar keeps a digging tool | `features/tool_rack/tool_rack_service.gd` (`GameSession.tool_rack`, `request_store` / `request_take` / `request_sell` / `request_delete` -> `_apply` -> `_on_rack_applied`), numbers `data/tool_rack/tool_rack_config.tres`; selling gives the upgrade back with `UpgradeService.host_revoke` (signal `upgrade_revoked`, the shop sells it again) | done |
| The rack in camp (a child of the shop table, stored tools on its pegs) and its E screen | `features/tool_rack/tool_rack_view.gd`, `tool_rack_panel.gd`; wiring `levels/pit_site_tool_rack.gd` | done |
| Hotbar leaves racked tools out | `ToolUser.owned_tools()` / `_owns()` / signal `hotbar_changed` (`features/tools/tool_user.gd`), `features/ui/hud/tool_bar.gd` | done |
| Tool rack debug panel, cheats, screenshots, tests | F3 "Tool rack"; cheats `rack_store`, `rack_take`, `tool_sell`, `tool_delete`, `rack_open` in `features/tool_rack/tool_rack_cheats.gd`; `tools/tool_rack_shots.gd`; `tests/tool_rack/test_tool_rack.gd` | done |
| Loading every .tres in a data folder | `core/resource_catalog.gd` | done |
| Ice data (the volume grid), litres removed | `features/ice/ice_volume.gd` | done |
| Loose ice pieces auto-collected | `features/ice/ice_volume.gd` (`remove_loose_pieces`), limits in `data/ice_config.tres` | done |
| Carve shape (organic chip) | `features/ice/carve_brush.gd`, `carve_op.gd` | done |
| Turning ice data into a mesh | `features/ice/ice_mesher.gd` | done |
| Smooth dug ice: chips round off ridges where they meet dug ice (`CarveOp.blend`, `CarveBrush.blend_max`), fins and spikes worn down after each chip (`CarveOp.smooth_passes`, `IceVolume.smooth_bumps`) | numbers `carve_blend_ratio`, `carve_smooth_passes` in `data/ice_config.tres`; set per chip in `features/ice/ice_service.gd` (`_apply_carve`) from `PitTerrain.chip_blend` / `chip_smooth_passes`; pit cut in `features/pit/pit_cut_shape.gd`; cheat `ice_smooth` in `pit_cheats.gd`; F3 line in `PitTerrain.debug_lines`; tests `tests/ice/test_smooth_digging.gd`; tunnel shots `tools/screenshot_tunnel.gd` | done |
| Ice chunk node (mesh + collision) | `features/ice/ice_chunk.gd` | done |
| Coarse ice collision players walk on (layer `ice_walk`) vs detailed collision tools aim at (layer `ice`) | `IceMesher.build_walk_faces()`, `ice_chunk.gd`, player mask in `player_controller.gd`, layers in `core/physics_layers.gd` | done |
| Specimen collision (primitive shapes per part, from `ShapeParts` on real models) | `features/specimen/specimen.gd` `_simple_shape()` | done |
| Carve validation, authority, RPC | `features/ice/ice_service.gd` | done |
| Flying ice debris (cosmetic) | `features/ice/ice_debris.gd` | done |
| A sound's files, volume, pitch spread, hearing distance and limits | `data/audio/sounds/<id>.tres` (`SoundDefinition`), files in `assets/audio/` | done |
| Play a sound from code | `features/audio/sfx.gd` (`Sfx.at()`, `Sfx.flat()`), hums that go on: `sound_loops.gd` | done |
| Digging sounds: hits, cracks, motors, saws | `features/audio/dig_sounds.gd`; which hit and motor a tool has: `hit_sound`, `motor_sound` in `data/tools/*.tres` | done |
| Footsteps, ladder rungs, landings | `features/audio/footsteps.gd` (ground picks the sound; set meta `step_sound` on a body to change it) | done |
| Sounds for selling, buying, finds, chests, letters, sunrise | `features/audio/camp_sounds.gd` | done |
| Robot, belt, press, polisher, winch and heater sounds | `features/audio/machine_sounds.gd` | done |
| Bear steps, work noises and voices | `features/audio/bear_sounds.gd` | done |
| Wind, pit air, drips, echo by depth, Bearville's bustle | `features/audio/ambience.gd`, numbers in `data/audio/audio_config.tres` | done |
| Button clicks and menu sounds | `features/audio/interface_sounds.gd` | done |
| Audio buses (Effects with echo, Ambience, Interface) | `default_bus_layout.tres` | done |
| Which sounds the pit level has | `levels/pit_site_audio.gd` | done |
| Ice material / shader (absorption tint, bubbles, cracks, frost on cuts, darker and bluer with depth, darker creases, own `light()` so the sun fades with depth) | `features/ice/ice.gdshader`, tunables in `ice_material.tres`, `top_y` set in `PitTerrain.build()`, crease value (vertex colour blue) from `IceMesher._openness` | done (third pass) |
| Buried find hollows drawn only near the camera (lag fix, B-018) | `PitMeshQueue.is_buried`, `PitTerrain._apply_result`, `IceChunk.set_draw_distance`, `buried_ice_draw_distance` in `data/pit/pit_config.tres` | done |
| Sealed pockets not drawn (lag fix, B-033): ice whose air can't be reached from the camera's air (a find's hollow nobody dug to, a hidden cave, a tunnel a cave-in closed) is hidden while the camera is in the open air; joined into pockets on a worker thread | `features/pit/pit_air_map.gd` (`PitTerrain.air_map`, `is_drawn`), worker pass `pit_air_pass.gd`, applied by `PitTerrain._apply_drawn` / `IceChunk.set_drawn`; numbers `air_block_cells`, `air_map_updates_per_second` in `data/pit/pit_config.tres`; cheat `pit_sealed on/off` (`pit_cheats.gd`); F3 "Ice" panel line; tests `tests/pit/test_pit_sealed.gd`; dev tool `tools/lag_probe.gd` (+ `lag_probe_steps.gd`: Avery's pit, frame and draw costs from a room 4 m down) | done |
| Dev tool: screenshots of holes of different depths, a bowl and a deep shaft (judge the ice look), optional frame times (`perf`) | `tools/ice_look.gd`, `tools/ice_look_steps.gd` | done |
| Scenery (mountains, camp, heater, flags, drifts, falling snow) | `levels/props/dig_site_props.tscn` (used by the pit) | done (placeholder art) |
| Tool shop looks + sign | `levels/props/shop_table_model.tscn` | done (placeholder art) |
| Sky, sun, fog | `levels/pit_site.tscn` (Environment, Sun) | done |
| Specimen shape (distance function; real models use only the hidden `ShapeParts` node) | `features/specimen/specimen_shape.gd` (`shape_meshes`) | done |
| Specimen exposure % and damage (chip core only) | `features/specimen/specimen.gd` (`penetration`), `specimen_service.gd` | done |
| Low-condition warning | `features/specimen/specimen_service.gd` (`condition_low`), HUD colour in `features/ui/hud/hud.gd` | done |
| Specimen data (bonus, size, compendium text) | `data/specimens/*.tres` | done |
| Find surface detail (bumpy, mottled look on placeholder parts) | `features/specimen/look/specimen_surface.gd`, numbers in `data/specimen_look.tres` | done |
| Asset purchase plan (what to buy first, cost, how it plugs in) | `docs/ASSET_PLAN.md` | done |
| Placeholder models (25 finds, built from simple shapes) | `features/specimen/placeholder/*.tscn`, data `data/specimens/*.tres`, which layer buries them in `data/pit/pit_config.tres` (`find_pool`, `mound_find_pool`); catalog checks in `tests/specimen/test_find_catalog.gd` | done (placeholder) |
| Real models: bone, fish, fox, penguins, Triceratops skull, UFO, plus pufferfish, pocket watch, king crab, Norse helmet, angler fish, blocky pixel miner, sea turtle, polar bear cub, narwhal, Frozen Ice King, frost dragon and the Sunken Cathedral (Tripo AI, .glb + hidden sphere stand-ins for gameplay) | scenes `features/specimen/models/*.tscn`, meshes/textures `assets/specimens/<find>/`, licences `docs/CREDITS.md`, tests `tests/specimen/test_real_models.gd` | done |
| Giant final finds (one per map, in the chamber under the pit), life-size: steam tugboat, Mosswick tree statue, Spinosaurus skeleton, mining locomotive, jade dragon (Avery) | `is_final` and `replaces` (the older giant it took over from, so saves keep it) in `features/specimen/specimen_definition.gd`; `data/specimens/<id>.tres`, `features/specimen/models/`, `assets/specimens/`; kept out of every layer pool (`tests/specimen/test_find_catalog.gd`); sizes `tests/pit/test_pit_giants.gd` | done |
| Camp and background art (Tripo AI): expedition tent, tool shop table, mountain range; models for the bear's stand, polar bear trader and owl curator | `levels/props/dig_site_props.tscn` (tent, 9 placed mountain ranges), `levels/props/shop_table_model.tscn`, `levels/props/bear_stand_model.tscn`, `polar_bear_model.tscn`, `owl_curator_model.tscn` (origin at the feet, facing +Z, metres); meshes `assets/camp/`, `assets/village/`; licences `docs/CREDITS.md` | done (village uses them from its own PR) |
| Hollowing the specimen out of the ice | `features/specimen/specimen.gd` (`cavity_parts`), `features/ice/ice_service.gd` (`hollow_out`) | done |
| Pack (carried ice) | `features/inventory/inventory_service.gd`, `data/inventory_config.tres` | done |
| Tools work with a full pack (nothing collected, flashing "PACK FULL" warning) | `IceService._apply_carve` -> `InventoryService.host_warn_full` / signal `pack_full_warning`; flash in `Hud.flash_pack_warning` (`features/ui/hud/hud.gd`), tunables `pack_warning_*` in `data/ui/ui_style.tres`; tests `tests/tools/test_full_pack.gd` | done |
| Selling ice, wallet | `features/economy/economy_service.gd` (`_apply_sell`, signal `ice_sold`), `wallet_state.gd`, `sell_station.gd` (on the `BearStand` node in the level) | done |
| Prices | `data/economy.tres` (base), layer value in `data/pit/pit_config.tres`, `sell_price` upgrades; combined in `EconomyService` | done |
| Upgrade purchase and effects | `features/upgrades/upgrade_service.gd`, `data/upgrades/*.tres`; services read a stat with `GameSession.stat(id, base)` and check an upgrade with `GameSession.owns(id)` (both safe when no upgrades are registered) | done |
| Player stats with upgrades applied | `features/upgrades/stat_block.gd`, `stat_ids.gd` | done |
| HUD (money, pack, progress) | `features/ui/hud/hud.gd`; stats card `stats_card.gd`; pit card `pit_hud.gd` | done |
| **UI pass (Avery, 2026-12-15)** | | |
| Fonts (Lilita One titles, Quicksand text), colours (white, cream, ice blue, green), HUD sizes, sign look | `data/ui/ui_style.tres` (class `core/ui_style_config.gd`), fonts `assets/fonts/` + `data/ui/fonts/*.tres`, helpers `core/ui_style.gd` (`UiStyle`) | done |
| Menu theme for every Control (rounded frosty buttons, panels, tabs, bars) | `data/ui/ui_theme.tres` (set in `project.godot` `gui/theme/custom`), built by `tools/make_ui_theme.gd` from `ui_style.tres`; `TitleLabel` variation for headings | done |
| Prompts with keycap badges ("Press E to sell" -> [E] Sell) | `features/ui/hud/prompt_view.gd`, `prompt_parser.gd` | done |
| Hints that change with what you do (bottom left), replacing the row of every key | `features/ui/hud/context_hints.gd`; which hints `levels/pit_site_ui.gd` (`hints`) | done |
| Control tips on / off (Avery): Settings switch, cheat `control_tips`; warnings such as the warmth meter stack above the tips, never under them | `GameSettings.control_tips`, `settings_panel.gd`; `Hud.add_corner_card()` | done |
| Every control listed (Settings > Show all controls, F1 card) | `features/ui/menus/controls_list.gd`, used by `features/settings/settings_panel.gd` and `hud.gd`; key `show_controls` | done |
| B build menu (ladder, support beam, rappel rope, ice compactor, Ice Robot, Hopper, conveyor belt, Block Compactor, Trading Chute; lamppost, hole cover, bridge, Decor; every card says what it costs and starts the same placing, see "Building anything") | `features/ui/menus/build_menu.gd`; entries and who owns what `levels/pit_site_ui.gd` (`_entries`); key `build_menu` | done |
| Floating world signs that fit their text and show only when close (bears, robots, hopper, compactors, bucket lift, tool shop) | `core/sign_tag.gd` (`SignTag`), backing shader `core/sign_backing.gdshader`, distance in `ui_style.tres` (`sign_show_distance`) | done |
| Board signs grow to fit their text (Bearville, lodge, museum, bear's stand, price board, job board, Dig here) | `UiStyle.fit_board` / `fit_board_pair`, `ShapeKit.board_label` (`core/shape_kit.gd`); Dig here plank in `levels/props/dig_here_sign.tscn` | done |
| UI icons (tools, build menu, jobs, coin, pack, find, depth, home) | `assets/ui/icons/*.png`, rendered by `tools/make_icons.gd` (+ `make_icons_steps.gd`, `make_icons_shapes.gd`) | done |
| UI debug panel, cheats, screenshots, tests | F3 "UI" and cheats `ui_build`, `ui_controls`, `ui_hints` in `levels/pit_site_ui.gd`; `tools/ui_shots.gd`; `tests/ui/test_ui_pass.gd` | done |
| **Guide: the first 30 minutes** (section 6.36, Avery 2026-12-25) | | |
| Next goal: which one, how far along, when done (measured from game state, never saved) | `features/guide/guide.gd`, `guide_goal.gd`, `guide_facts.gd`; goals `data/guide/goals/*.tres` (file name order); card `features/ui/hud/goal_card.gd` (in `PitHud.add_card`) | done |
| The polar bear leads the first dig, its way over the ice, the arrow over the goal | `features/guide/guide_bear.gd`, `guide_path.gd`, `goal_marker.gd`; borrowed with `VillageView.lend_bear` / `take_back_bear` | done |
| First-time hints, each shown once per player | `features/guide/guide_hints.gd`, `guide_hint.gd`, events `guide_triggers.gd`; hints `data/guide/hints/*.tres`; card `features/ui/hud/hint_card.gd` (in `Hud.add_right_card`); seen ones `GameSettings.seen_hints` | done |
| Guide wiring, places (mound, stand, shop, tent, board), on/off switches | `levels/pit_site_guide.gd`; switches `features/settings/settings_panel.gd` (`_build_guide`); numbers `data/guide/guide_config.tres` | done |
| "Dig here" sign in a pit without mounds (most Small pits): beside the nearest top-layer find | `levels/pit_site_ui.gd` (`_over_shallow_find`) | done |
| Guide debug panel, cheats, pictures and film, tests | F3 "Guide"; `guide_skip`, `guide_reset`, `guide_hint` in `features/guide/guide_cheats.gd`; `tools/guide_shots.gd`; `tests/guide/` | done |
| "Dig here" sign placement | `levels/pit_site_ui.gd` (`place_dig_here_sign`, was in `pit_site.gd`) | done |
| Shop screen ("Shop" tab: next step of each line) | `features/ui/shop/shop_panel.gd` | done |
| Shop tech tree (Avery: upgrades as a tree, not a list): 10 categories down the left (Tools, Pack, Skills, Automation with Bears and Robots paths, Production, Survival, Exploration, Bearville, Museum, Trade), cards joined by lines, details and Buy on the right | `features/ui/shop/shop_panel.gd` (screen), `tech_tree_view.gd` (one category's cards and lines), `tech_node_card.gd` (a card), `tech_detail_panel.gd` (picked upgrade, Buy); layout math `features/upgrades/tech_tree_layout.gd`; categories and card sizes `data/tech_tree/tech_tree_config.tres` (`TechTreeConfig`, `TechCategory`); each upgrade's `category` / `branch` in its `.tres`; cheat `unlock_category <id>`; screenshots `tools/tech_tree_shots.gd`. "Coming later" tools are no longer shown | done |
| Tech tree upgrades for bears, robots, blocks, Bearville and the museum (stats `bear_dig_speed`, `bear_haul`, `bear_hire_cost`, `bear_wage`, `robot_dig_speed`, `block_price`, `build_cost`, `find_bonus`) | `data/upgrades/automation/bear_*.tres`, `robot_*.tres`, `hydraulic_press.tres`, `block_polisher.tres`; `data/upgrades/recruiting_posters.tres`, `fish_market.tres`, `builder_sleds.tres`, `ice_quarry_carts.tres`, `owls_appraisal.tres`, `display_cases.tres`, `grand_opening.tres`; read in `WorkerService` (`next_cost`, `wage`, dig, haul), `RobotService._upgrade_speed`, `ConveyorService._block_multiplier`, `VillageService.needed`, `SpecimenService._find_bonus` | done |
| Save / load | `features/save/save_service.gd`, `save_migrations.gd` | done |
| Safe saving and backups (5 of your pit about 10 minutes apart, the last 3 pits a new pit replaced), falling back to a backup when the save is damaged | `features/save/save_files.gd` (`SaveFiles`), numbers `data/save/save_config.tres`; the message in `levels/pit_site.gd` | done |
| Title screen > Go back to an older save | `features/ui/title/backup_list.gd` -> `SaveService.restore_backup()` | done |
| Crash reports: notice a crash at the next start, write a report, card on the title screen with the folder | `features/crash_reports/` (section 6.39), `features/ui/title/crash_notice.gd` | done |
| Windows version that runs without Godot (zip), engine licence texts | `tools/build_windows.sh`, `tools/write_licences.gd`, `export_presets.cfg`; version number `config/version` in `project.godot` (and the two version lines in `export_presets.cfg`) | done |
| Game icon | `assets/ui/app_icon.png` | done (placeholder) |
| Debug overlay (one label per panel, laid out again only when its text changes: B-033) and cheat console | `features/debug/*`, cheats in each feature's `*_cheats.gd`; every panel and cheat of the pit level registered by `levels/pit_site_debug.gd` (`PitSiteDebug`, was `level_common.gd`) | done |
| Automated tests | all at once `tools/run_tests.sh`; runner `tests/run_tests.gd`, base classes `tests/test_case.gd` and `tests/level_test.gd` (`LevelTest.open_pit`: tests that need the pit level), `tests/<system>/test_*.gd` | done |
| Unit tests for the pack, rumor letters and Find Scanner (no level needed) | `tests/inventory/test_inventory.gd`, `tests/rumors/test_rumors.gd`, `tests/scanner/test_scanner.gd` | done |
| **Open pit** (section 6.12; the whole game since 2026-12-07) | | |
| Pit level assembly (services, camp, finds, ladders, UI) | `levels/pit_site.gd`, `levels/pit_site.tscn` (screens that stop walking while open: one line each in `_watch_menus()`); debug panels and cheats `levels/pit_site_debug.gd`; the local player's gear (tether) `levels/pit_player_gear.gd`; the chamber's wiring (build per pit, show when deep, slowed fall) `levels/pit_site_chamber.gd` | done |
| Pit size, layers (thickness, tool tier, value, colour, which finds) | `data/pit/pit_config.tres`, classes `features/pit/pit_config.gd`, `pit_layer.gd` | done |
| Pit sizes (Small / Standard / Large; co-op always Large): picked on the title screen or in Pit menu > Start a new pit, saved and synced with the seed | sizes `data/pit/pit_config.tres` (`sizes`, `default_size`, `coop_size`), class `features/pit/pit_size.gd`, `PitConfig.use_size()`, `PitService.size` / `request_new_pit(size)`; the camp is always at the world origin (`levels/pit_site.gd` `_place_camp`); hosting blocked outside a Large pit in `features/ui/menus/coop_tab.gd` | done |
| Random find placement per new game (seeded, by layer): about one find per `find_spacing` x `find_spacing` m per layer (8 m at the top, 18 m at the bottom), spread apart, pools repeat in big pits | `features/pit/pit_layout.gd` (`find_count`, `_picks`, `find_spread`), started by `pit_service.gd`; tests `tests/pit/test_pit_density.gd` | done |
| Giant final find in the chamber under the pit (one per seed from `final_finds`), claimed with E for its bonus | pick `PitLayout.final_find`; the cave, model, plaque and rope `features/pit/pit_chamber.gd` (a bowl from the rim down to a small floor; `chamber_*` in `pit_config.gd`); claim `PitService.request_claim_final` -> `_apply_claim_final` (pays, records, saved as `final_claimed`); slowed fall `PlayerController.fall_speed_limit`; cheats `pit_chamber`, `pit_bottom`, `pit_claim`; Chamber debug panel | done |
| Raised mounds near camp with small starter finds | `features/pit/pit_mounds.gd` (placement, shape), raised by `PitTerrain.add_mounds` / `PitVolume.add_shape`, numbers in `data/pit/pit_config.tres` (Mounds) | done |
| "Dig here" sign at the mound nearest camp | look `levels/props/dig_here_sign.tscn`, spot `PitMounds.nearest` / `sign_spot`, placed by `levels/pit_site_ui.gd` `place_dig_here_sign()` | done |
| Pit ice data (sparse chunks, "all air" marker) | `features/pit/pit_volume.gd` (cutting) on its base `pit_store.gd` (the chunks, reading them, save data), save bytes `pit_volume_codec.gd`; dense copies for carving and meshing `PitVolume.extract()` -> `features/pit/pit_region.gd` (`PitRegion.from_volume`) | done |
| Cutting a chip or a find's hollow out of the pit (block skipping); filling in a mound's shape | `features/pit/pit_cut_shape.gd` (`cut`, `fill`; `_cut_chip_block` is the brush's math written out for speed) | done |
| What a tool may cut (layer hardness, soft zone around finds, rock skin along the rim, camp posts) | `features/pit/pit_rules.gd`, message in `pit_terrain.gd` `blocked_message` | done |
| Pit meshing on worker threads (chips first, a new or loaded pit in the background nearest first), flat untouched sheets (top, and the underside seen from the chamber) | `features/pit/pit_mesh_queue.gd`, `pit_meshes.gd` (base of `PitTerrain`; `rebuild_soon`), `pit_surface.gd` (`make_bottom`); mesher `IceMesher.build_region` / `build_walk_region` | done |
| Layer colours in the ice | `features/ice/ice.gdshader` (`deep_layer_tint`), `IceVolume.layer_shade` / `PitRegion.layer_shade` | done |
| Round, irregular pit rim (Avery) that widens going down: ice only inside it, rock skin along it; air gap under the ice | `features/pit/pit_outline.gd` (`columns`, `chunk_states`; `outline_radius`, `outline_wobble`, `outline_widen`, `floor_gap_cells` in `data/pit/pit_config.tres`, `PitConfig.rim_scale` / `floor_y`), `pit_rules.gd` (`outline_at`, `original`), used by `pit_volume.gd`, `pit_region.gd`, `pit_surface.gd`, `pit_layout.gd`, `pit_mounds.gd` | done |
| Lift a player out if they end up inside the ice (eyes in solid ice for 1 s) | `features/pit/pit_stuck_guard.gd` (`PitStuckGuard`), owned by `levels/pit_site.gd`; debug panel "Stuck guard" | done |
| Pit walls and camp island (snowy ground, a rock wall that leans out with the rim, deck and posts); the chamber below builds its own rock | `features/pit/pit_surroundings.gd`, `pit_chamber.gd`; both make their rock from triangles with `PitSurroundings.faces_body()` | done |
| Ice that can be carved | `features/ice/ice_terrain.gd` (base of `PitTerrain`) | done |
| Tool tier sent with every chip | `features/ice/carve_op.gd` (`tier`), set in `ice_service.gd` | done |
| Deeper ice is worth more (value-weighted pack) | `IceCarveResult.value_litres`, `InventoryService.host_add_ice` / `get_value`, `EconomyService` sell | done |
| Several finds at once (focus find for the HUD, discovered / freed per find) | `features/specimen/specimen_service.gd` | done |
| Ladders (L or B menu: blueprint at the foot of the wall you look at, climb, take down with E) | `features/machines/machine_service.gd`, `ladder.gd`, blueprint kind `machine_kinds.gd`; climbing in `features/player/player_controller.gd` (`_ladder_speed`, `_ladder_climb`: S/Ctrl down, W toward where you look), layer `ladder` | done |
| Bucket lift (sells ice sent up from the pit, by a player or a hauler bear: `host_load_bucket`) | `features/machines/bucket_lift.gd` (base of `MachineService`), `machine_view.gd`, models of the crane, bucket and ice compactor `pit_machine_models.gd`, rope spot and bucket floor `levels/pit_site_bucket.gd`, upgrade `data/upgrades/pit/bucket_lift.tres` | done |
| Ice compactor (C or B menu; building it again moves it) | `features/machines/machine_service.gd`, blueprint kind `machine_kinds.gd`, `InventoryService.host_compact`, upgrade `data/upgrades/pit/ice_compactor.tres` | done |
| Rumor letters (one per layer, the ancient civilization end goal) | `features/rumors/rumor_service.gd`, letters `data/rumors/*.tres` | done |
| Snowbird that brings each letter (cosmetic) | `features/rumors/snowbird.gd`, started in `levels/pit_site.gd` | done (placeholder art) |
| Find Scanner (R): buried finds glow through the ice | `features/scanner/scanner.gd`, `scanner_glow.gdshader`, `data/scanner/scanner_config.tres`, upgrades `data/upgrades/pit/scanner_*.tres` | done |
| Rescue tether (T): pulled up to camp | `features/machines/tether.gd`, numbers in `data/pit/machine_config.tres`, upgrade `data/upgrades/pit/rescue_tether.tres` | done |
| Find collection (every kind ever freed, across pits; saved) | `features/collection/collection_service.gd`, cheats `collection_cheats.gd` | done |
| Display copies of find models, their visible size (museum, chamber) | `features/collection/find_models.gd` (was the find board, replaced by the walk-in museum 2026-12-09) | done |
| Collection records: first-found date, expedition, best quality, times found; regular vs giant progress; kinds still missing | `features/collection/collection_service.gd` (`record_of`, `regular_progress`, `giant_progress`, `missing_ids`) | done |
| Rappel hooks (H): hang a rope over an edge, climb it fast, E on the hook pulls it up; saved with the pit | `features/rappel/rappel_service.gd` (state), `rope.gd`, `rappel_view.gd`, `rappel_kinds.gd` (blueprint kind, finds the edge you point at), `rappel_cheats.gd`; numbers `data/pit/rappel_config.tres`, upgrade `data/upgrades/pit/rappel_hooks.tres`; rope speed read by `PlayerController._ladder_speed()` (zone meta `climb_speed`); tests `tests/rappel/test_rappel.gd` | done |
| Cold cases (about 5 finds each; closing one pays a reward once) and the Pit menu's "Cases" tab | `features/cold_cases/cold_case_service.gd` (derived from the collection), cases in `data/cold_cases/*.tres`, cheats `cold_case_cheats.gd`; tab `features/ui/menus/cases_tab.gd`; tests `tests/cold_cases/test_cold_cases.gd` | done |
| **Caves, cave-ins and cold** (sections 6.22 to 6.24) | | |
| Hidden caves carved from the pit's seed (chains of round rooms with a flat floor, from Firn down, away from finds) | `features/caves/cave_layout.gd`, numbers `data/caves/cave_config.tres`; carved for every pit by `levels/pit_site_hazards.gd` (`PitSiteHazards`, the level's wiring for caves, cave-ins and cold) | done |
| Cave chests: next hidden upgrade, then money; open chests saved (section `caves`) | `features/caves/cave_service.gd`, `cave_chest.gd`, `cave_view.gd`; cheats `cave_cheats.gd`; F3 "Caves" | done (placeholder art) |
| Hidden upgrades (only in caves, never in the shop) | `data/upgrades/caves/*.tres` (`UpgradeDefinition.hidden`), `UpgradeService.get_hidden_definitions()`; `get_all_definitions()` leaves them out | done |
| Cave-ins under ice roofs deep down, rubble ice for every PC | `features/cave_ins/cave_in_service.gd`, `cave_in_view.gd`, rubble `PitTerrain.fill_shape()`; numbers `data/cave_ins/cave_in_config.tres`; cheats `cave_in_cheats.gd`; F3 "Cave-ins" | done |
| Cave-in stages: 12 s of cracks and creaks (a beam stops it), ice blocks falling around the trapped player, black screen, game over | `features/cave_ins/cave_in_collapse.gd` (host, RPCs), `cave_in.gd`, `cave_in_effect.gd`, `cave_in_blocks.gd`, `cave_in_roof.gd`; warning card `features/ui/hud/cave_in_alert.gd`; holding the player still `PlayerController.pinned`; `GameOverScreen.black_out()`; screenshots `tools/cave_in_shots.gd` | done (placeholder sounds) |
| Support beams (B build menu > Support beam to stand one, E to take down; section `cave_ins`) | `features/cave_ins/support_beam.gd`, `beam_kinds.gd` (blueprint), action `place_beam` (no key of its own) in `project.godot`; upgrades `data/upgrades/support_beams.tres`, `more_support_beams.tres` (stat `support_beams`) | done (placeholder art) |
| Ice Robots (G): bore straight down to the bottom, leave an ice shell around finds, launch their ice to the nearest Hopper with room (section `robots`) | `features/automation/robot_service.gd` (`_apply_launch` uses `HopperService.host_target`), math `robot_bore.gd`, cut tier `CarveOp.ROBOT_TIER` + `PitRules.shell_boxes` (`PitTerrain.set_shell_boxes`), carve `IceService.host_machine_carve`; upgrades `data/upgrades/automation/ice_robot.tres`, `ice_robot_2.tres`; its sign hangs on the tripod at the surface (`AutomationView._make_robot`, height `sign_height`) | done (placeholder art) |
| Hoppers beside the pit, as many as you build: catch launched ice and hold it (E takes it into your pack) or feed their own conveyor line; never sell by themselves (Avery) (section `hopper`, a list) | `features/automation/hopper_service.gd` (ice: `host_target`, `host_add_to`), its base class `hopper_list.gd` (`hoppers`, `host_build`, `front_world`), older one-hopper saves read by `automation_saves.gd`; upgrade `data/upgrades/automation/ice_hopper.tres` | done (placeholder art) |
| Hopper names ("Hopper 1", "Hopper 2", ... in build order; click a name in the bear list or right-click the hopper to rename it; in the `hopper` section as `names`) | `features/automation/hopper_names.gd` (`HopperService.names`: `name_of`, `request_rename`), box `features/ui/menus/hopper_rename_box.gd` (opened by `levels/pit_site_automation.gd`), aiming `features/workers/worker_placer.gd` (`aimed_hopper`), length `hopper_name_max` in `data/automation/automation_config.tres`; cheat `hopper_rename`; tests `tests/automation/test_hopper_names.gd`; screenshots `tools/hopper_shots.gd` | done |
| Conveyor lines, as many as you build (Avery): each Hopper's belts run to a Block Compactor, a Trading Chute or the bear shop; each compactor's blocks run on to a chute or the shop, or wait for a hauler or E. Arrows point the way the ice really rides, only connected lines turn a belt round (BUGS B-043) (section `conveyor`) | `features/automation/conveyor_belts.gd` (belts, compactors, chutes, `retrace`, `lines`), `conveyor_service.gd` (riding loads, pressing, stock, chute sales), line math `automation_line.gd` (`trace_from`, `trace_network`, `flow_all`, `split`, `port`), arrows `belt_arrows.gd`; upgrade `data/upgrades/automation/conveyor_line.tres` | done (placeholder art) |
| Block Compactor price: blocks sell for 1.5x loose ice to start (Avery), raised by Hydraulic Press (+0.2), Block Polisher (+0.3) and Block Engraver (+0.4) (stat `block_price`) | `AutomationConfig.block_value_multiplier` in `data/automation/automation_config.tres`, `ConveyorService._block_multiplier`; upgrades `data/upgrades/automation/hydraulic_press.tres`, `block_polisher.tres`, `block_engraver.tres` | done |
| Trading Chute (Avery): a machine that sells whatever a belt brings it, blocks or loose ice | `ConveyorBelts.host_build_chute`, sales `ConveyorService._apply_sale` (reason `trading_chute`), model `AutomationModels.chute`; upgrade `data/upgrades/automation/trading_chute.tres` (`AutomationConfig.chute_upgrade`) | done (placeholder art) |
| Line machines (Avery): Belt Splitter (one belt in, two out, shared evenly), Storage Silo (holds 10,000 L when the line backs up), Sorter (each kind of ice down its own belt; E picks the belts), Ice Polisher (blocks sell for 1.5x more; Blue Ice and deeper turns into clear ice) (section `line_machines`) | `features/automation/line_machine_service.gd` (`GameSession.line_machines`: ice in and out, polishing), its base class `line_machine_list.gd` (the built machines, sorter routes), ice batches `ice_load.gd`, stores `ice_store.gd`, looks `line_machine_view.gd` + `line_machine_models.gd`, sorter screen `features/ui/menus/sorter_box.gd`; which ice turns clear `clear_min_layer` in `data/automation/automation_config.tres`; upgrades `data/upgrades/automation/belt_splitter.tres`, `storage_silo.tres`, `ice_sorter.tres`, `ice_polisher.tres`; cheats `line_machine_cheats.gd`; tests `tests/automation/test_line_machines.gd`; screenshots `tools/line_machine_shots.gd` | done (placeholder art) |
| Bear artist and ice sculptures (Avery): a shop upgrade from 33 m; a bear with the Artist job carves clear ice at an Ice Polisher into sculptures; E on one sells it or puts it up on Bearville's street (kept in new pits; in section `workers`) | `features/workers/worker_artist.gd` (`WorkerService.artist`), shapes `sculpture_models.gd`, looks `sculpture_view.gd`, box `features/ui/menus/sculpture_box.gd`, spots `VillageLayout.street_spot`; upgrade `data/upgrades/automation/bear_artist.tres`; numbers in `data/workers/worker_config.tres` | done (placeholder art) |
| Building anything (Avery's flow, the same for every build menu item): B menu (or a quick key: L, C, H, G, V, M) > pick it > its see-through blueprint follows the mouse, red with the reason where it can't go > left-click places it (wheel turns it, Esc or right-click stops) > E fills it with ice. Belts: click the machine it starts from, click the ground for each bend, click the machine it ends at (or E). X cancels a blueprint or takes down a belt, robot, hole cover, bridge or decor. No N key | placing `features/blueprints/blueprint_placer.gd` (outline `blueprint_ghost.gd`, where you point `blueprint_aim.gd`); belts and quick keys `features/automation/automation_placer.gd` (extends it), belt preview `automation_preview.gd`; what each thing costs and where it fits: one BlueprintKind each in `automation_kinds.gd`, `features/machines/machine_kinds.gd`, `features/rappel/rappel_kinds.gd`, `features/cave_ins/beam_kinds.gd`, `features/building/building_kinds.gd`; tests `tests/blueprints/test_blueprint_placing.gd`; screenshots `tools/placing_shots.gd`; keys `place_hopper`, `place_block_compactor`, `cancel_blueprint` (X), no key for `place_belt`, `place_trading_chute` in `project.godot`; menu entries `levels/pit_site_ui.gd` (`_entries`, `_blurb`); tools held off while placing (`PitSiteAutomation.set_player`) | done |
| Blueprints (Avery): pay to place (first machine of a kind $500, each next one $1,000 more; belts $50 per metre), they stay saved until built or cancelled (money and ice back), fill with ice from your pack (E; a belt pours on into the belt blueprints joined to it); the outline glows blue and fills in with the machine's colours from the bottom up (belts from start to end) (section `blueprints`) | `features/blueprints/blueprint_service.gd`, `blueprint_kind.gd`, joined belt runs `blueprint_runs.gd`, looks `blueprint_view.gd`, `blueprint_look.gd`, shaders `blueprint_solid.gdshader`, `blueprint_ghost.gdshader`; numbers in `data/automation/automation_config.tres` (Building group); cheats `blueprint_cheats.gd`; tests `tests/blueprints/test_blueprints.gd`; screenshots `tools/blueprint_shots.gd` | done |
| Automation looks, numbers, cheats, level wiring; night rule hook for machines (`AutomationWork.works`) | `features/automation/automation_view.gd` (robots, flights), `yard_view.gd` (hoppers, compactors, chutes, belts, riding loads, "+$" pops, press stamping), `automation_models.gd` (every model; shapes in `robot_models.gd`, `yard_models.gd`, `belt_models.gd`, shared `machine_parts.gd`; line machines in `line_machine_models.gd`), `automation_work.gd`; `data/automation/automation_config.tres`; `automation_cheats.gd`; `levels/pit_site_automation.gd`; tests `tests/automation/test_automation.gd`, `test_belt_direction.gd` | done |
| Bear workers: hire once 3 igloos stand in Bearville (`VillageService.count_built`) ($500 doubling, $50 a day, paid at sunrise), the bear list for jobs (digger, hauler, conveyor operator) and the hauler's "Ice to:" list (the bear shop or any hopper by name, `hopper_id`), from the job board (E) or a right-click on a bear (section `workers`). Worker bears find their way through open air only (floors with headroom, ladders only in open shafts; no way means they wait). Diggers dig a staircase of ladders (stages that turn a quarter, each leaving a landing, a ladder in each) instead of a straight shaft and climb down when a player digs out under them. Diggers dig toward the nearest find, leave a block of ice on it, run to camp and wave; E on a waving digger and it leads you to the find; then the next find. Haulers fetch from diggers and from compactors with no belt to sell on (never from Ice Robots or hoppers, Avery), and carry sawn blocks left on the floor (up to `loose_block_litres`, `IceBlockService.host_take_by_bear`) to the bear shop, a full (stopped) digger first; deep in the pit they tip their load into the bucket lift instead of climbing out; Hauling Sledges counts for all of them. Diggers and haulers stand ladders and support beams; right-click the ice marks a dig spot; operators face their machine | `features/workers/worker_service.gd` (digging, beams), `worker_crew.gd` (bear list, hiring, wages, roles, piles), `worker_diggers.gd` (find jobs, waving, guiding) + `worker_finds.gd` (nearest find, the dig plan around it), `worker_paths.gd` (pathfinding) + `worker_floors.gd` (floors and headroom per column, `set_walk_surfaces` for bridges) + `worker_route.gd` (points and ladders) + `worker_heap.gd`, `worker_stairs.gd` (staircase of ladders), `worker_builds.gd` (bear ladders and beams), `worker_haulers.gd` (hauler trips and rests) + `worker_sources.gd` (what they fetch) + `worker_routes.gd` (out and home walks, when to use the lift) + `worker_haul.gd` (walk timing), `worker_marks.gd` (dig marks), `worker_sectors.gd`, `worker_view.gd` (`board_used`, walking bears, waving, E to guide, mark flags), `worker_board.gd` (job board), `worker_placer.gd` (right-click), `worker_debug.gd`, bear list `features/ui/menus/bear_roster.gd`, opened by `levels/pit_site_automation.gd`, key `assign_role` in `project.godot`; bear ladders `MachineService.host_place_bear_ladder`, bear beams `CaveInService.host_place_bear_beam`; numbers `data/workers/*.tres`; cheats `worker_cheats.gd`; tests `tests/automation/test_workers.gd`, `test_bear_hauling.gd`, `test_digger_finds.gd`, `test_bear_open_air.gd`; screenshots `tools/hauler_shots.gd`, `tools/stair_shots.gd` | done (placeholder art) |
| Pit depth milestones (3 / 7 / 12 / 25 / 33 m) and upgrades locked until a depth (`UpgradeDefinition.min_depth`, section `milestones`) | `features/milestones/milestone_service.gd`, `data/milestones/milestone_config.tres`, check in `UpgradeService.depth_allows()`, shown by `tech_tree_view.gd` and `shop_panel.gd` | done |
| Deep cold: warmth, slower when cold, back to camp when frozen (at night without a jacket freezing kills, section 6.30) | `features/cold/cold_meter.gd`, `data/cold/cold_config.tres`, `PlayerController.speed_scale`; HUD `features/ui/hud/warmth_bar.gd`; cheats `cold_cheats.gd`; F3 "Cold" | done |
| Jackets (stat `cold_drain`) | `data/upgrades/insulated_jacket.tres`, `expedition_parka.tres` | done |
| Tests for caves, cave-ins, beams and cold; screenshots | `tests/caves/test_caves.gd`; `tools/hazard_shots.gd`, `hazard_shot_steps.gd` | done |
| Dark pit: the ice hides what's a few metres behind it, sunlight fades with depth (ice shader pass 4) | `features/ice/ice.gdshader` (`see_range`, opaque `ALPHA`), numbers `features/ice/ice_material.tres` | done |
| Dug ice stays visible through the ice (shallow tunnels and pockets you dug, also inside mounds; not find hollows or caves): a top-down map of dug runs the ice shader marches into (pass 5) | `features/pit/pit_dug_map.gd` (`PitTerrain.dug_map`, `mark_initial` from `subtract_shape`), numbers `dug_map_*` in `data/pit/pit_config.tres` and `dug_*` in the shader; test `tests/pit/test_pit_dug_map.gd`; F3 "Ice" panel line | done |
| Headlamp: faint glow around you below 1 m, a beam once the team owns a lamp (section 6.28) | `features/headlamp/headlamp.gd` (a child of `levels/pit_site_hazards.gd` that follows the local player's camera, so it survives joining a game, BUGS B-046), numbers `data/headlamp/headlamp_config.tres`; cheats `headlamp_cheats.gd`; F3 "Headlamp" | done |
| Lamp upgrades (stat `headlamp`): Headlamp, Miner's Lamp | `data/upgrades/pit/headlamp_1.tres`, `headlamp_2.tres` | done |
| Day and night cycle (12 min day, 12 min night; a day starts at sunrise; section 6.29) | clock `features/daynight/day_night_service.gd` (`GameSession.day_night`, save section `day_night`), look `day_night_look.gd` + `day_night_view.gd` (sun, moon, sky, fog, camp lanterns), HUD clock `day_clock.gd`, numbers `data/daynight/day_night_config.tres`; wired by `levels/pit_site_expedition.gd`; cheats `day_night_cheats.gd`; F3 "Day / night"; tests `tests/daynight/test_day_night.gd`; screenshots `tools/daynight_shots.gd` | done |
| Ice glow dims at night | `features/ice/ice.gdshader` (`sky_light`), set by `DayNightLook.apply` | done |
| Bears paid at sunrise | `WorkerService._on_sunrise` (fallback `day_seconds` timer without a clock) | done |
| **Death and sleeping** (section 6.30) | | |
| Nights are deadly without a jacket: warmth drains anywhere outside the tent at night unless the team owns the Insulated Jacket or Expedition Parka; freezing then kills (by day a deep freeze still sends you to camp) | `features/cold/cold_meter.gd` (`night_is_deadly`, `sheltered`, `drain_now`, signal `froze_to_death`), numbers `night_drain`, `night_proof_upgrades`, `shelter_radius` in `data/cold/cold_config.tres` | done |
| Cave-ins kill: crushed near where the roof falls, buried and suffocated in the rest of the rubble | `CaveInCollapse._apply_fall` / `_apply_caught` (signal `caught(peer, cause)`), `crush_radius` in `data/cave_ins/cave_in_config.tres` | done |
| The local player's death (cause, heading and hint; alone holds every save) | `features/survival/player_death.gd` (`PlayerDeath`), `SaveService.hold_saves` | done |
| Game-over card (alone: Load last save / Start over, Quit to the title screen; co-op: Wake up at camp); the game pauses behind it | `features/ui/menus/game_over_screen.gd`; reload and wake-up in `levels/pit_site_survival.gd` | done |
| Sleeping bag in the camp tent (E to sleep) | `features/survival/sleeping_bag.gd`, spot and look in `data/survival/survival_config.tres` | done (placeholder art) |
| Sleeping through the night: everyone in the bag -> next sunrise (bears paid), save | `features/survival/sleep_service.gd` (`GameSession.sleep`), `DayNightService.host_skip_to_sunrise()`; screen `features/survival/sleep_view.gd` | done |
| Death and sleep wiring, F3 "Survival", cheats `die`, `sleep`, `wake`; tests; screenshots | `levels/pit_site_survival.gd` (`PitSiteSurvival`), `features/survival/survival_cheats.gd`; `tests/survival/test_survival.gd`, cave-in death in `tests/caves/test_caves.gd`; screenshots `tools/survival_shots.gd` | done |
| Headlamp comes on anywhere at night | `Headlamp._night()`, `on_at_darkness` in `data/headlamp/headlamp_config.tres` | done |
| Screenshots: a fresh pit from the surface and a 12 m shaft, with each lamp level | `tools/pit_dark_look.gd`, `tools/pit_dark_look_steps.gd` | done |
| **Polar bear and Bearville** (section 6.19) | | |
| Polar bear's ice stand (replaces the sell crate): at the pit's edge, to the right of Bearville as you face it from the pit (Avery), so belts can reach it; counter, price board per layer, progress to the next building, "Gone building" card | node `BearStand` in `levels/pit_site.tscn` (press E: `SellStation`; meta `machine` = `shop` so a belt can end there), looks `features/village/bear_stand_view.gd`, placed by `village_site.gd` (`_place_stand`, signal `stand_moved`), where `VillageLayout.stand()`, numbers `stand_past_rim`, `stand_right_of_town` | done (placeholder art) |
| Which layer's ice a pack holds (best value per litre in the pack) | `InventoryService.get_best_rate()` (`features/inventory/inventory_service.gd`), mapped to a layer by `VillageService.grade_for_rate()` | done |
| Town progress: litres of ice sold toward the next building, the town plan (fire pit first, stadium last), what each is made of; save section `village` | `features/village/village_service.gd`, numbers and ice colours `data/village/village_config.tres` | done |
| Where the town is (square past the rim, special building spots, rings of homes, street, the town pole, the stand, the bear's paths) | `features/village/village_layout.gd` | done |
| Tall buildings from Blue Ice down (Avery: skyscrapers, a stadium): townhouse, apartments, clock tower, high rise, skyscraper, crystal tower, frost spire, stadium | shapes `features/village/village_tall.gd` (what goes where) and `village_storeys.gd` (storeys, windows, roofs), spots `tall_spots` and the bear's `lane_radii` / `lane_links` in `data/village/village_config.tres`; clock, beacons, hockey, fans and solid shapes `village_fittings.gd`; lit after dark by `village_night.gd`; tests `tests/village/test_tall_buildings.gd` | done |
| Building shapes (homes: igloo, big igloo, ice house; special: fire pit, town square, ice tower, lodge, great hall): ice blocks, timber doors, windows and roofs, snow, icicles | catalogue `features/village/village_buildings.gd`, shapes `village_homes.gd` and `village_landmarks.gd`, how to lay a window, door or roof `village_parts.gd`; shown by `village_building.gd` (one `village_layer.gd` per material) | done |
| How Bearville's ice, timber, snow, windows and flames look; lanterns, glowing igloos and chimney smoke | shaders `features/village/look/`, pictures `assets/village/surfaces/` (made by `tools/village_textures.py`), lights `features/village/village_lights.gd` | done |
| The bear's trip to build (stand, walk round the rim, plot, back) every 750 lbs of ice stored (`VillageConfig.trip_lbs`, `VillageService.built_fraction()`), partly built buildings, the bear model; bear families | `features/village/bear_trip.gd`, `polar_bear.gd`, `village_view.gd` | done (placeholder art) |
| How bears look: one realistic body for the trader, workers, artist and families, fur in layers (`fur_detail` in the graphics presets), fitted clothes, blinking and looking around | `features/village/bear_skin.gd` (`BearSkin`: bones, `wear()`), `bear_fur.gd` + `bear_fur.gdshader`, `bear_life.gd`, `bear_skin.gdshader`, `bear_cloth.gdshader`; numbers `data/village/bear_look.tres`; meshes `assets/village/bear/` made by `tools/bear_rig/build_bear_looks.gd` (`bear_cut.gd`, `bear_ties.gd`, `bear_tailor.gd`); tests `tests/village/test_bear_looks.gd` | done |
| How bears move: feet that follow the ground they cover (no sliding), smooth turns, the poses (stand, walk, wave, work, climb), knees that bend | `features/village/bear_gait.gd` (`BearGait`, pure), `polar_bear.gd` (poses), `bear_skin.gd` (`aim_arm`, `aim_leg`); facing a ladder `WorkerHaul.walk_pose`; tests `tests/village/test_bear_walk.gd`; check with the model lab's `steps` job | done |
| Village wiring, F3 "Village" panel, cheats | `features/village/village_site.gd`, `village_cheats.gd`; tests `tests/village/test_village.gd`; screenshots `tools/village_shots.gd` | done |
| **Owl museum** (section 6.20) | | |
| Walk-in museum past the rim (boardwalk from the deck, door facing camp), owl curator who announces each find it buys; freed finds fly to their stand | `features/museum/museum.gd` (placement, flight, owl), shell `museum_building.gd`, where each stand goes `museum_layout.gd`, one stand + label `museum_exhibit.gd`, numbers and owl lines `data/museum/museum_config.tres`; boardwalk direction `walkway_degrees` in `data/pit/pit_config.tres` (no mounds across it, `PitMounds._on_walkway`); made by `levels/pit_site.gd`; "The owl curator paid" in `features/ui/hud/hud.gd` | done (placeholder art) |
| Museum curves along the pit's edge (Avery 2026-12-31): the curve from the rim, the door at the boardwalk | `features/museum/museum_site.gd` (curve and door), `look/hall_bend.gd` (bends the straight plan), `museum_solids.gd` (floors and walls to bump into); numbers `gap_past_rim`, `wall_past_rim`, `soften_degrees` in `data/museum/museum_config.tres` | done |
| Hearthstar (Avery 2026-12-31): five pieces, one per environment's lost city; its stand in the museum lights up when whole | which pieces are found `features/hearthstar/hearthstar_service.gd` (`GameSession.hearthstar.request_take_piece(index)`), pieces and frame `hearthstar_model.gd`, stand `hearthstar_stand.gd` (put up by `Museum._build`), numbers and words `data/hearthstar/hearthstar_config.tres`, made by `levels/pit_site_expedition.gd`; F3 "Hearthstar", `hearthstar_piece`, `hearthstar_reset`; tests `tests/hearthstar/` | stand done; nothing gives pieces until the lost cities are in |
| Museum ice colour per expedition: blue, green, amber, red, pink (Avery 2026-12-31) | `data/museum/tints/*.tres` (`look/museum_tint.gd`), order in `MuseumConfig.tints`, set in `Museum.bind` -> `MuseumLight.set_tint`; the colours go into `museum_ice.gdshader` | done |
| Ice hall look: arched windows, vaults, ribs, buttresses, portico, chandelier, wall lamps, ice stands and tables (Avery 2026-12-19) | put together in `features/museum/museum_building.gd`; pieces in `features/museum/look/`: `hall_shell.gd` (one vaulted hall), `hall_end.gd` (round ends), `museum_entrance.gd` (entrance hall), `arched_wall.gd` (walls and windows), `museum_facade.gd`, `ice_chandelier.gd`, `museum_stands.gd`, `hall_mesh.gd` (triangles); materials `data/museum/museum_*.tres`; sizes `data/museum/museum_config.tres`; tests `tests/museum/test_museum_hall.gd` | done |
| Museum light by day and night (sun shafts, window glow, lamp brightness) | `features/museum/look/museum_light.gd`, wired by `Museum.follow_light` in `levels/pit_site.gd` | done |
| Museum stands: small finds on tables along the walls, medium on podiums, large on large stands, giant finds in the Giant Finds Hall; the hall gets more lanes (wider) past `max_hall_length` | `features/museum/museum_layout.gd` (`kind_of`, size limits `small_max` / `large_min` in `museum_config.tres`) | done |
| Giant finds at real size on long low stands, and the length of their hall (Avery) | `features/museum/giant_rows.gd`; sizes `giant_*` in `museum_config.tres`; a model's real size `FindModels.real_size` | done |
| Exhibit labels (name, first found date and expedition, best quality %, quality word, times found) | `MuseumExhibit.label_text` in `features/museum/museum_exhibit.gd` | done |
| Screenshots of the museum and an expedition sky | `tools/museum_shots.gd`, `museum_shot_steps.gd` | done |
| **Expeditions** (section 6.21) | | |
| Expedition number, site, giant find per expedition, past expeditions; next expedition after the claim | `features/expedition/expedition_service.gd` (node `Services/ExpeditionService`, made by `levels/pit_site_expedition.gd`), sites `data/expedition/sites/*.tres`, order `data/expedition/expedition_config.tres` | done |
| Site look (sky, fog, sun) and the "Expedition N" banner | each site's colours `data/expedition/sites/*.tres`, blended with the time of day by `features/daynight/day_night_look.gd`, applied by `levels/pit_site_expedition.gd` (`features/expedition/expedition_look.gd` is the plain, no-clock version) | done |
| Expedition tab in the Tab menu (museum progress, giant find, start the next expedition, history) | `features/ui/menus/expedition_tab.gd` (in `pit_menu.gd`) | done |
| Which kinds of find a pit holds: about half per pit, each kind at most once per pit, missing kinds first, so all regular finds are collected in 2 to 3 expeditions | `features/pit/pit_find_plan.gd` (used by `pit_layout.gd`), numbers in `data/pit/pit_config.tres` (Expeditions); missing list frozen in `PitService.wanted`; tests `tests/pit/test_find_spread.gd` (also 150 stand-in kinds) | done |
| F3 "Expedition" panel, `expedition_next`, `expedition_claim`, `expedition_missing` | `features/expedition/expedition_cheats.gd` | done |
| F3 "Museum" panel, `museum_visit`, `owl_say` | `features/museum/museum_cheats.gd` | done |
| **Building & Decor, visible upgrades** (sections 6.32, 6.33, Avery 2026-12-20) | | |
| Building & Decor tech tree category (paths Lights, Paths, Decor; 14 upgrades) and 10+ upgrades in every category | `data/tech_tree/tech_tree_config.tres` (category `building`), `data/upgrades/building/*.tres`; new cards in every category `data/upgrades/*.tres` (generator `/mnt/project-files/tech-tree-2/specs.py`); test `tests/upgrades/test_tech_tree.gd` (`test_every_category_has_upgrades`: 10 or more) | done |
| Lampposts, hole covers (E opens and closes them like a trap door), bridges from the deck to the rim, decor (pines, planters, fountain, snowmen, benches, bunting, campfire, ice sculpture, totem): build menu cards and the Decor sub-menu; save section `building` | `features/building/building_service.gd`, `building_rules.gd`, `building_view.gd`, `building_kinds.gd` (blueprints), `data/building/building_config.tres`; wiring `levels/pit_site_building.gd` (cards via `PitSiteUi.add_build_entries`, sub-menu = a second `BuildMenu` with `"pick"` entries); models `core/prop_kit.gd`; cheats `building_cheats.gd`; F3 "Building"; tests `tests/building/test_building.gd` | done (placeholder art) |
| Night pause: at night machines and operator bears only work with a light nearby (camp lanterns, lampposts, campfires); Robot Floodlights let robots dig anywhere | `features/building/night_light.gd` (`GameSession.lights.works_at_night`), shared rule `features/automation/automation_work.gd` (`AutomationWork.set_rule` / `works`), robots `RobotService.works_now` (sign: "Stopped for the night"); nightfall hint `PitSiteBuilding._warn_dark_machines`; radius stat `lamp_radius` | done (hopper, belts and compactors follow once the conveyor thread's guard lands) |
| Bears' path searches spread over frames | `features/workers/worker_path_queue.gd` (`WorkerService.path_queue`, stepped each frame; `path_ms_per_frame` in `data/workers/worker_config.tres`), tests `tests/automation/test_path_queue.gd` | done |
| Bridges for the bears' walk grid | `PitSiteBuilding._share_bridges` -> `WorkerPaths.set_walk_surfaces(boxes)` (added by the bears thread), boxes from `BuildingRules.bridge_boxes` | waiting on the bears thread |
| Visible upgrades: props that appear at the museum, Bearville, the bear's stand and the camp while an upgrade is owned (also for upgrades bought before) | `features/upgrade_looks/upgrade_looks.gd`, list `data/upgrade_looks/upgrade_looks.tres` (generator `/mnt/project-files/tech-tree-2/looks.py`), anchors in `levels/pit_site_looks.gd`, `Museum.front_anchor` / `hall_anchor` / `giant_anchor`, `VillageView.looks_anchor`; props `core/prop_kit_town.gd`, `core/prop_kit_museum.gd`; F3 "Upgrade looks"; cheat `unlock_all_upgrades` | done (placeholder art) |
| Bearville's lampposts (spread out, more as the bear builds) and recruiting posters (lodge wall, lampposts, town pole) | `features/village/village_decor.gd` (`VillageView.decor`), spots `village_lamps.gd`, numbers in `data/village/village_config.tres`; poster model `PropKitTown.bear_poster` | done |
| Glass cases over every museum stand (Glass Display Cases) | `MuseumExhibit.set_glass`, `Museum._apply_glass`, `MuseumConfig.glass_upgrade` / `glass_margin` | done |
| Robot Floodlights on each robot's tripod | `features/automation/robot_lamps.gd` (made by `PitSiteLooks`), `AutomationConfig.floodlight_upgrade` | done |
| Museum ticket income (Ticket Booth, Gift Shop, Penguin Tour Guide: stat `museum_tickets`, paid per kind on show at sunrise) | `features/museum/museum_tickets.gd` | done |
| New upgrade stats read where they are used: `cave_in_chance` (CaveInService), `warmth_recover` (ColdMeter), `climb_speed` (PlayerController._ladder_speed), `scanner_cooldown` / `scanner_glow` (Scanner), `tether_speed` (Tether), `lift_trip` / `bucket_capacity` / `compact_ratio` (MachineService) | `features/upgrades/stat_ids.gd` and those files | done |
| Expedition tab: a rumour of a big find, never its name until claimed (Avery) | `ExpeditionTab.giant_line` in `features/ui/menus/expedition_tab.gd` | done |
| Museum owl faces the door (BUGS B-045) | `Museum._build` (`owl.rotation.y` from `owl_spot`) | done |
| Dev tools: screenshots before / after every upgrade and at night; load every script to catch parse errors fast | `tools/upgrade_look_shots.gd` (+ `_steps`), `tools/compile_check.gd` | done |
| Game viewer: one web page to browse the pit's layers, tech tree, finds, cold cases and prices, with a list of gaps (too expensive for its depth, layers where nothing opens, letters naming the wrong depth) | `tools/game_viewer.gd` starts `tools/game_viewer/game_viewer_steps.gd`; data `game_viewer_data.gd`, gaps `game_viewer_checks.gd`, pictures `game_viewer_pictures.gd`, the page itself `page.html`; thresholds `data/game_viewer/game_viewer_config.tres`; tests `tests/game_viewer/test_game_viewer.gd` | done |
| Detailed models built in code (worn edges, turned shapes, tubes, cut plates, drill threads), one mesh and one material per model | `core/look/mesh_forge.gd` (base `forge_surface.gd`), what parts are made of `finish.gd`; tests `tests/look/test_mesh_forge.gd` | done |
| Look of those models: paint chipped to bare metal, grime, wood grain, snow on top of machines | `core/look/worn_look.gdshaderinc` (shared with the blueprint shader), numbers per kind in `data/look/worn_tool.tres`, `worn_machine.tres`, `worn_moving_part.tres` | done |
| Placeholder shapes helper (boxes, spheres, sticks, labels) | `core/shape_kit.gd` | done |
| Pit HUD (depth, layer, tool needed, finds, letters) and Pit menu (Tab) | `features/ui/hud/pit_hud.gd`, `features/ui/menus/pit_menu.gd` | done |
| Credits on the title screen (the CC BY ice recordings need it) | `features/ui/title/credits_panel.gd`; full list `docs/CREDITS.md` | done |
| Title screen (Continue / Play or New pit with a size, Settings, Credits, Exit); the game starts here | `levels/title_screen.tscn`, `features/ui/title/title_screen.gd`; the choice is handed to the pit level by `features/pit/pit_launch.gd` (`PitLaunch`); Pit menu "Save and quit to the title screen" in `pit_menu.gd` -> `levels/pit_site.gd` `_quit_to_title` | done |
| Ice shown as a weight: lbs by default, kg in Settings, whole numbers (the game counts litres inside); host messages carry `IceWeight.tag()` and the HUD expands it | `core/ice_weight.gd` (`IceWeight`), density and default unit in `data/settings/settings_config.tres`, `GameSettings.weight_unit`; used by `stats_card.gd`, `hud.gd`, `automation_view.gd`, `machine_view.gd`, `bear_stand_view.gd`; tests `tests/settings/test_ice_weight.gd` | done |
| Settings (main, effects and wind volume, mouse sensitivity, graphics Low / Medium / High, ice weight unit) on this PC only | `features/settings/game_settings.gd` (`GameSettings.current()`, `user://settings.cfg`), `graphics_preset.gd`, `settings_config.gd`, presets in `data/settings/settings_config.tres`; panel `features/settings/settings_panel.gd` (title screen and Pit menu > Settings); applied by `levels/pit_site.gd` `_apply_settings` (viewport scale, MSAA, SSAO, glow, shadows) and `IceTerrain.set_detail` (ice shader `detail`) | done |
| Loading screen (melting ice block) while a pit is built or loaded | `features/ui/loading/loading_screen.gd`, `melting_block.gd`, tips and timings `data/ui/loading_config.tres`; shown by `levels/pit_site.gd` on `PitService.pit_loading` and in `_build_pit` | done |
| Pit save file (`pit_1.save`; the only save file since the single-block levels were removed) | `features/save/save_service.gd` (`save_path`, `_build_sections`) | done |
| Where a frame's time goes (graphics card, scripts, physics) at the top of F3 | `features/debug/debug_overlay.gd` `_speed_line()` | done |
| Pit speed checks (chip cost per tool, frames while meshing, memory and save size, walking in a trench) | `tests/perf/test_pit_performance.gd`; correctness `tests/pit/test_pit_volume.gd`, `tests/integration/test_pit_site.gd` | done |
| Speed test: plays 6 places the same way in every version, compares with the versions before (cheat `speed_test`, `tools/speed_test.sh`) | `features/speed_test/` (`speed_runner.gd` `PLACES`, `speed_probe.gd`, `scenarios/`); target computer and limits `data/speed_test/speed_target.tres`; tools `tools/speed_test.gd`, `tools/speed_report.gd` (+ `_steps`); tests `tests/speed_test/` | done |
| Speed tracker page (charts per version) | `docs/speed/index.html`, built from `docs/speed/history.json` and `template.html` by `tools/speed_report.gd` | done |
| Dev tools (ice benchmark, litres per swing per tool size, long-dig soak test, screenshots, gallery of all finds) | `tools/bench_ice.gd`, `tools/bench_tools.gd`, `tools/soak_ice.gd`, `tools/screenshot.gd` | done |
| Dev tool: model lab. Web viewer of every model (Tripo and built in code), before and after pictures of what a change did to the models, paw-step charts for the bears | `tools/model_lab/` (`README.md` there; list of models `model_catalog.gd`, `make_viewer.sh`, `before_after.sh`, job `steps` in `lab_steps.gd` with the math in `footfalls.gd`); tests `tests/model_lab/test_model_lab.gd` | done |
| Worker bears' clothes (hard hat and vest colours, the artist's beret and smock) | `features/workers/worker_outfit.gd` (`WorkerOutfit`: which outfit), the clothes themselves `BearSkin.wear()`; used by `worker_view.gd` and the bear list | done |
| The five environments' look: land, sky, town extras and names, lost cities, lost bears, 25 finds each (Avery) | `features/environments/` (`README.md` there), `data/environments/looks/*.tres`, `data/environments/layouts/*.tres`, `assets/environments/` | art done, not in play |
| The 84 new finds and the Ember Dragon | models `assets/specimens/<find>/`, scenes `features/specimen/models/`, definitions `data/environments/finds/` (move to `data/specimens/` to put one in play) | art done, not in play |
| Dev tool: pictures of the environments | `tools/environment_shots.gd`, `tools/environment_shot_steps.gd` | done |
| Dev tool: pictures of the giants in their chamber | `tools/chamber_shots.gd`, `tools/chamber_shot_steps.gd` | done |

---

## 6. Systems

Each system below lists: responsibility, files, data flow, signals, and how to debug. Each feature folder also gets a short `README.md` that repeats its own section, so the explanation sits next to the code.

### 6.1 Ice (deformation)

**Responsibility:** store the ice block as volume data, carve organic chunks out of it where tools hit, rebuild the visible mesh and collision, and report how many litres each carve removed. Does **not** know about money, players or tools.

**How it works (approach):**
- The block is a 3D grid of numbers (a "signed distance field", SDF). Each number says how far that point is from the ice surface: negative = inside ice, positive = air.
- A carve subtracts a **brush** shape from the field: a sphere whose radius is wobbled by seeded noise, so every chip is irregular and organic rather than a cube. Brush size and roughness come from the tool.
- The grid is split into **chunks** (e.g. 16 x 16 x 16 cells, about 4 cm per cell for Tier 1). Only chunks touched by a carve are rebuilt.
- Each touched chunk is turned into a smooth mesh with **marching cubes / surface nets**, and gets a matching collision shape for tools to aim at, plus a coarser one (every 2nd grid point, about 4x fewer triangles) that players walk on (BUGS B-006).
- Litres removed = sum of how much each cell went from ice to air x cell volume. This is the number the economy uses.
- Every carve is described by a small, deterministic **CarveOp** (`position, direction, radius, roughness, seed`). Applying the same op on every PC gives the same result, so in multiplayer we only send these tiny ops, not meshes.

**As built (Milestone 1):** 4 cm cells, 8x8x8-cell chunks (216 chunks for the 1.5 m block). Carving changes the data instantly on the main thread (~1 ms); touched chunks (typically 8 to 15) are re-meshed on `WorkerThreadPool` from a copy-on-write snapshot and swapped in a frame or two later (max 12 per frame). The specimen's space is hollowed out of the ice at startup, slightly smaller than the model, so the ice wraps it without a visible seam. See `docs/DECISIONS.md` for the measured numbers.

**Files:** `ice_volume.gd` (grid data, apply CarveOp, litres removed), `ice_terrain.gd` (base of the node that owns the ice; in the game that is `PitTerrain`), `ice_config.gd`, `carve_brush.gd` (brush shape math), `ice_mesher.gd` (grid -> mesh, pure function), `ice_chunk.gd/.tscn` (MeshInstance3D + StaticBody3D), `ice_service.gd` (authority, validation, RPC), `ice_debris.gd` (cosmetic flying chips, not networked), `ice.gdshader`.

**Loose pieces:** after each chip, pieces of ice near it that are no longer attached to the block (and are at most 3 L) are removed and paid into the pack with the chip. Bigger free pieces stay.

**Signals:** `IceService.carve_applied(op: CarveOp, result: IceCarveResult, by_peer: int)`, `IceVolume.chunk_rebuilt(chunk_coord: Vector3i)`.

**Performance plan / technical risk:** remeshing in GDScript may be too slow for big tools. Mitigations, in order: run meshing on `WorkerThreadPool`, limit rebuilds per frame, then move only `ice_mesher.gd` to a C++ GDExtension or a compute shader *behind the same function signature*. An alternative is the open-source **Voxel Tools** plugin (Zylann) which already does smooth SDF terrain with editing; it is powerful but adds a large dependency that must keep pace with Godot updates. **Milestone 1 starts with a 2-day spike comparing the two before we commit** (recorded in `docs/DECISIONS.md`).

**How to debug:**
- Debug overlay: `F3` shows chunk boundaries, chunks rebuilt last frame, and remesh time (ms).
- Cheat `ice_reset` regenerates the block; `ice_carve_test` fires a fixed CarveOp so a bug can be reproduced exactly.
- Unit tests: carving the same op twice is deterministic; litres removed for a known sphere match the math within 2%.
- Holes in mesh or "invisible walls": check that collision rebuilt for the same chunk (log category `ice`).

### 6.2 Specimen

**Responsibility:** the frozen creature. Tracks how exposed it is (%), its condition (damage), and declares it "freed".

**How it works:** the specimen mesh has a few hundred pre-baked **sample points** on its surface. After each carve, the points near the carve are checked against the ice field: if a point is in air, it's exposed. Exposure % = exposed points / all points. If a carve brush overlaps the specimen's own collision shape, damage is applied scaled by tool "impact". At >= 95 % exposure the specimen is freed.

**Files:** `specimen.gd/.tscn` (mesh, sample points, collision), `specimen_service.gd` (authority), `data/specimens/*.tres` (`SpecimenDefinition`: mesh, block size, base bonus, damage sensitivity).

**Signals:** `exposure_changed(percent: float)`, `condition_changed(percent: float)`, `specimen_freed(definition: SpecimenDefinition, condition: float)`.

**Debug:** overlay draws sample points (red = buried, green = exposed); cheat `specimen_reveal 90` carves to 90 % exposure.

### 6.3 Tools

**Responsibility:** what the player holds, aiming (raycast), swing timing/cooldown, and turning a hit into `IceService.request_carve()`. Does **not** modify ice itself.

**Files:** `tool_definition.gd` (Resource: id, display name, tier (hardness it cuts), rank (ladder order), starts_owned, beam_length, motion, model, brush radius, roughness, swing cooldown, reach, specimen impact, model, sounds), `tool_user.gd` (component on the player), `tool_view.gd` (first-person model + animation), `tool_models.gd` (picks the model from `hand_`, `power_` and `heat_tool_models.gd`), `data/tools/*.tres`. Prices live on the matching shop upgrade (`data/upgrades/tool_*.tres`).

**Heat tools** (`melts = true`) are a side branch: they melt a smooth hole (roughness 0, `CarveOp.melt` for steam instead of chips), are listed after the ladder in the tool bar, are never picked by `equip_best()` or named in "you need a ..." hints (`ToolCatalog.get_ladder()` vs `get_heat_tools()`). Their melt water goes in the pack at `water_value_ratio` of the ice's value only if the team owns the Water Canister; otherwise it drains away. A full pack never stops any tool: it just collects nothing and flashes the pack full warning.

**Beam tools** (`beam_length > 0`: ice auger, steam lance, thermal lance, mining laser) cut a capsule instead of a ball: it starts at the hit and runs `beam_length` along the aim. The op carries `length` and `axis`, so every PC cuts the same shape. Specimen damage is checked at points along the whole beam. The mining laser has `specimen_impact` 0, so it never harms a find.

**Signals:** `ToolUser.swung(tool: ToolDefinition, hit: bool)`, `ToolUser.equipped(tool: ToolDefinition)`.

**Debug:** overlay shows current tool, effective stats after upgrades, and the last raycast hit point. Cheats `give_tool <id>` (own it and hold it, e.g. `give_tool hair_dryer`), `unlock_tools` (ladder and heat tools), `unlock_upgrade water_canister`.

### 6.4 Inventory (the pack)

**Responsibility:** how much ice each player is carrying, and pack capacity. Host-owned; each client sees its own pack.

**Files:** `inventory_service.gd`, `pack_state.gd`.

**Signals:** `pack_changed(peer_id: int, litres: float, capacity: float)`, `pack_full(peer_id: int)`, `pack_full_warning(peer_id: int)` (a tool hit ice the full pack could not take; tools never stop on a full pack).

**Debug:** overlay shows pack for each peer; cheat `fill_pack`.

### 6.5 Economy

**Responsibility:** the wallet, selling ice, and paying for things. The **only** place money changes.

**Files:** `economy_service.gd` (`request_sell`, `request_spend`, `_apply_*`), `wallet_state.gd`, `sell_station.gd/.tscn` (the crate you interact with; it only calls `request_sell`), `data/economy.tres` (`EconomyConfig`: price per litre, specimen bonus multiplier).

**Signals:** `money_changed(new_total: int, delta: int, reason: StringName)`.

Money is stored as an **integer** (whole dollars) to avoid rounding bugs. Every change records a `reason` (`&"sell"`, `&"buy_upgrade"`, `&"specimen_bonus"`, `&"cheat"`), and the last 50 transactions are kept in memory and shown on the debug overlay.

**Debug:** cheat `add_money 1000`; transaction log in overlay; unit tests for sell math.

### 6.6 Upgrades

**Responsibility:** what can be bought, what's owned, and computing final stats (base tool stats + upgrade modifiers).

**Files:** `upgrade_definition.gd` (Resource: id, cost, requirement, list of stat modifiers, tech tree `category` and `branch`), `tech_category.gd` + `tech_tree_config.gd` (`data/tech_tree/tech_tree_config.tres`: the 10 categories and card sizes), `tech_tree_layout.gd` (pure math: card grid per category, unit-tested), `upgrade_service.gd` (`request_buy`, which asks EconomyService to spend first), `stat_block.gd` (pure function: base stats + modifiers -> final stats), `data/upgrades/*.tres`.

**Signals:** `upgrade_purchased(upgrade_id: StringName)`, `stats_changed()`, `tools_changed()`.

**Debug:** overlay lists owned upgrades and final stats; cheats `unlock_upgrade <id>`, `unlock_category <id>`; the overlay also lists owned / total per tech tree category; `stat_block.gd` is fully unit-tested since it is pure math.

### 6.7 Player

**Responsibility:** first-person movement, camera, interaction prompt ("Press E to sell"), and holding a `ToolUser`. Input only runs on the PC that owns this player.

**Files:** `player.tscn`, `player_controller.gd` (CharacterBody3D movement), `player_camera.gd`, `interactor.gd` (raycast for interactables), `player_spawner.gd` (spawns one player per peer using `MultiplayerSpawner`).

**Networking:** each player's position, look direction and held tool are synced with a `MultiplayerSynchronizer`; the owning peer is authority over its own movement (normal for co-op), but **not** over money, ice or inventory.

**Joining (late-join sync):** a joining PC removes its own offline player, connects, then asks the host for the whole dig. The host sends the same sections a save file has (`SaveService.build_save_data()`), and the client loads them with `SaveService.apply_sections()`. The client's own save is never written while it is a client. Leaving reloads the level, which loads its own save again. Code: `features/coop/coop_service.gd`.

**Debug:** overlay shows position, velocity, on-floor, climbing, authority peer id. Cheats `noclip`, `unstuck`.

**Climbing:** `LedgeClimber` (pure helper, only asks "would the body fit here?") finds a ledge in front of the player. Steps up to `step_height` are walked up; ledges up to `mantle_height` are climbed while jump is held, so a player can always get out of a pit they dug (BUGS B-005).

### 6.8 Networking

**Responsibility:** start a session (offline, host, join), track peers, and expose `Net.is_host()`. Hides *which* backend is in use.

**Backends:** `offline_backend.gd` (Godot's `OfflineMultiplayerPeer`, used for single-player and Milestone 1), `enet_backend.gd` (LAN/localhost testing), `steam_backend.gd` (GodotSteam + SteamMultiplayerPeer; the "address" is the host's Steam ID).

**Steam lobbies:** `steam/steam_lobby.gd`, a child of `Net` reached as `Net.steam`. It talks to the GodotSteam plugin by name (`Engine.get_singleton("Steam")`), so the project runs without the plugin and Steam simply shows as unavailable. Flow: `CoopService.request_host_steam()` → `Net.steam.request_create_lobby()` → `lobby_hosted` → `CoopService` calls `Net.start_host(Net.steam.make_backend())`. Joining: invite / friends list / `request_join_steam(lobby)` → `lobby_entered(owner)` → `Net.join(steam backend, owner Steam ID)`. `SteamLobby` never starts sessions itself. Settings (App ID) in `data/steam_config.tres`. Debug: F3 "Steam" panel; cheats `steam_host`, `steam_join <lobby>`, `steam_friends`.

**Rules:** only services send RPCs, and every RPC has a comment saying who may call it. Late joiners receive a full snapshot: each service implements `get_snapshot() -> Dictionary` and `load_snapshot(data)`, which are the same functions save/load uses.

**Signals:** `Net.peer_joined(id)`, `Net.peer_left(id)`, `Net.session_started()`, `Net.session_ended(reason)`.

**Debug:** overlay shows backend, peer list, ping. Log category `net` logs every RPC in dev builds. Run two game windows on one PC with the ENet backend (Godot's "Debug > Run multiple instances").

### 6.9 UI

**Responsibility:** HUD (stats card, pit card, prompts with keycaps, hints, hotbar, F1 controls), shop, pit menu, build menu, bear list. **Read-only**: listens to service signals; calls `request_*` to act. The build menu presses the picked item's own input action (`Input.parse_input_event`), so placing stays in each feature's placer.

**Look:** every Control uses `data/ui/ui_theme.tres`; code-built HUD parts style themselves with `UiStyle` (fonts and colours from `data/ui/ui_style.tres`). World signs: `SignTag` for floating signs, `UiStyle.fit_board` for text on boards, `ShapeKit.label` picks the font.

**Files:** `features/ui/hud/`, `features/ui/shop/`, `features/ui/menus/`, `core/ui_style.gd`, `core/sign_tag.gd`, level wiring `levels/pit_site_ui.gd`. One scene + one script per screen.

**Debug:** if a number on screen is wrong, compare with the debug overlay (which reads the service directly). If the overlay is right, the bug is in UI; if wrong, it's in the service.

### 6.10 Save data

**Responsibility:** save and load progress. Host only.

**Format:** `user://saves/pit_1.save`, containing a header (`schema_version`, game version, date) and one section per service from `get_snapshot()`. The ice volume is stored compressed. Saves happen on quit, on specimen freed, and every 2 minutes (`data/save/save_config.tres`).

**Safe writing and backups:** `SaveFiles` writes `pit_1.save.tmp` first and only then moves it over the save, so a crash or a full disk while saving never costs the save. Every 10 minutes or so the replaced save becomes `pit_1_backup_1.save` (up to 5). A save of another pit (a new pit was started) becomes `pit_1_old_pit_1.save` (up to 3) and that pit's backups go, so a damaged save never loads a different pit. A save that can't be read is renamed to `.bad`, the newest readable backup is loaded, and the player is told. The title screen lists all backups; going back to one keeps the replaced save in the same list.

**Versioning:** every save has `schema_version`. `save_migrations.gd` has one function per version bump (`_migrate_1_to_2`), so old saves never break silently.

**Debug:** F3 "Save" panel; cheats `save_dump` (the save as readable text), `save_backups` (list them), `save_break` (ruin the save on purpose, then quit and continue to see the backup load), `save_delete`. Tests: `tests/save/`.

### 6.11 Debug tools

`features/debug/`: an overlay toggled with `F3` (one panel per system, each panel owned by that system) and a cheat console on the `~` key. Both are switched off in release builds (`switch_off()`), but stay in the level: a freed node crashes a release build as soon as something asks it a question (BUGS B-062). **Every new system should add a panel and the cheats it needs to reproduce bugs.**

### 6.12 Pit (open pit prototype)

**Responsibility:** one big round pit (an irregular circle 31 to 39 m across, 23.5 m deep, 7 layers from Fresh Snowpack to Primordial Ice, each needing a better tool: toothpick, chisel, ice pick, steel pickaxe, power chisel, jackhammer, thermal drill) that you dig out, with finds placed at random by layer each new game and three raised mounds near camp that each hold a small starter find. Deeper layers are worth more. The camp is an island you can't dig.

**How it works:**
- `PitVolume` is the same kind of signed-distance grid as the block (6 cm cells), but stored **sparsely** in 16-cell chunks. Untouched chunks hold no numbers (they are computed from the flat surface); chunks you dug out completely keep only an "all air" marker. Memory grows with what you dug, not with the pit size (a 108 m³ dig: about 5 MB, save about 380 KB).
- Each carve copies the small region it touches into a dense `PitRegion` (an `IceVolume`), so the existing loose-piece code and mesher work unchanged, then writes the changed points back.
- `PitCutShape` checks 4x4x4 blocks of points first: blocks outside the chip are skipped and blocks deep inside are set to air without computing noise.
- Hardness: every `CarveOp` carries the tool's `tier`. `PitRules.is_protected` refuses points in a layer whose `min_tool_tier` is higher, except inside a **soft zone** around each find (so careful extraction with small tools still works), and always refuses the rock skin and camp posts. The player gets a "too hard, you need X" message.
- Meshing: dirty chunks are snapshotted and meshed on `WorkerThreadPool`, then swapped in on the main thread within a time budget (`PitMeshQueue`). Chunks a chip changed go first; the ice around the finds of a new or loaded pit is meshed a few chunks at a time in the background, nearest the camp first, so a new pit opens in about 3 s. Chunks never touched are drawn by one flat sheet (`PitSurface`).
- Rim: `PitOutline` gives the pit's irregular round edge (a radius with three sine waves, fixed by the config, not the seed). Untouched ice only exists inside it (`PitVolume._original` takes the larger of "above the surface" and "outside the rim", from a cached per-column grid). The rim's surface chunks are meshed for real when a pit is made (`rim_chunks`); the flat sheet skips columns fully outside. About one grid point of ice next to the rim is rock skin (`PitRules`), with the rock wall mesh right behind it.
- Mounds: `PitMounds` places them from the seed and gives their shape (a snow-drift-like height field with a wobbly outline, soft foot and gentle ripples, all from a hash of the mound's box); they are added as ice with `PitVolume.add_shape` when the pit is made. Ice above the flat surface can be cut by any tool.
- Finds: `PitLayout.place(config, seed)` gives the same layout on every PC, so only the seed is saved and synced. `pit_site.gd` hollows each find out when the pit is built.

**Data flow:** `PitService.request_new_pit` → host `_apply_new_pit` picks a seed → every PC `_on_pit_applied` → `pit_started(seed, fresh)` → `pit_site._build_pit`. Chips go through `IceService` exactly like the levels mode.

**Files:** see `features/pit/README.md`.

**Signals:** `PitService.pit_started(seed: int, fresh: bool)`, `PitTerrain.ice_changed(area: AABB)`, `IceTerrain.chunk_rebuilt(chunk: Vector3i)`.

**Debug:** F3 "Pit" panel; cheats `pit_new`, `pit_seed <n>`, `pit_finds`, `pit_goto_find <n>`, `pit_shaft <m>`, `pit_carve_test`.

### 6.13 Machines

**Responsibility:** ladders, the bucket lift, the ice compactor and the rescue tether. Host authority for where the machines are and what they carry. The tether (`tether.gd`, T) only moves the local player, like walking does.

**How it works:** ladders are a list of `{pos, yaw, height}` synced as a whole; built from blueprints like everything else (`MachineKinds`); the player climbs when touching a ladder's zone (layer `ladder`). The bucket waits at the bottom of the pit under the crane; loading it takes the ice (and its value) from your pack, it rides up for a time that grows with depth, and sells at the top through `EconomyService.host_sell_ice`. The compactor calls `InventoryService.host_compact`, which squeezes only loose (not yet compacted) ice.

Hauler bears load it with `host_load_bucket` (section 6.26); a bear's load sells without a message.

**Files:** see `features/machines/README.md`. **Signals:** `ladders_changed`, `bucket_changed`, `compactor_changed`. **Debug:** F3 "Machines" panel; cheats `give_machines`, `ladders_clear`, `bucket_send`.

### 6.14 Rumors

**Responsibility:** letters at camp that point to the next layer and to the end goal (an ancient civilization deep in the ice). A snowbird (`snowbird.gd`, cosmetic) flies in with each one.

**How it works:** each letter is a `RumorLetter` resource with a trigger (pit started, layer reached, all finds freed). The host tracks the deepest layer reached from carves and delivers letters to every PC by RPC. Saved as the delivered ids.

**Files:** see `features/rumors/README.md`. **Signals:** `RumorService.letter_delivered(letter)`. **Debug:** F3 "Rumors" panel; cheat `letter <id>`.

### 6.15 Scanner

**Responsibility:** the Find Scanner. Press R and every buried find within range glows through the ice for a few seconds (range 8 m, 16 m or the whole pit, by upgrade level; 6 s recharge).

**How it works:** draws copies of each find's visible meshes with a glow shader that ignores depth, then fades them out. It changes no game state, so nothing is networked; which levels the team owns comes from `UpgradeService`.

**Files:** see `features/scanner/README.md`. **Signals:** `Scanner.scanned(count, range_m)`, `Scanner.scan_refused(reason)` (the HUD shows both). **Debug:** F3 "Scanner" panel; cheat `scan`.

### 6.16 Collection

**Responsibility:** remembers every kind of find the team has freed, across pits and expeditions (times freed, best condition, when and on which expedition it was first found; the host stamps the time so every PC stores the same date). Shown in the walk-in museum (6.20). Tells new pits which kinds are still missing (`missing_ids`).

**Flow:** `SpecimenService.specimen_freed` -> the level calls `Museum.fly_in(find)` (the find is hidden and a copy flies to its stand) -> on the host `CollectionService._apply_collect()` -> `_on_collected()` on every PC -> `collected` -> the stand shows the model once the flight lands.

**Files:** see `features/collection/README.md`. **Save:** section `collection`. **Debug:** F3 "Collection" panel; cheats `collect_all`, `collect <id>`, `collection_clear`.

### 6.17 Rappel

**Responsibility:** ropes the team hangs from hooks on the pit rim or a dug ledge, for fast trips up and down. Host authority for where the ropes hang. Does **not** move players: a rope's climb zone is on layer `ladder` with meta `climb_speed`, and `PlayerController` climbs any ladder zone at that zone's speed.

**Flow:** H -> a blueprint (`RappelKinds.find_edge`: from your feet the way you point until the floor drops by `min_drop`, then the floor below) -> filled with ice -> host `host_build_rope(top, bottom_y)` -> `_apply_build_rope()` -> `_on_ropes_applied()` on every PC -> `ropes_changed` -> `RappelView` rebuilds the `Rope` nodes. E on a hook -> `request_remove_rope(index)`.

**Files:** see `features/rappel/README.md`. **Save:** section `rappel` (also sent to late joiners). **Debug:** F3 "Rappel" panel; cheats `give_hooks`, `rope_here`, `ropes_clear`.

### 6.18 Cold cases

**Responsibility:** groups of finds that tell a story. A case is closed when every one of its finds is in the collection. Works this out on every PC from `CollectionService.records`, so it has no save section; the host pays the reward through `EconomyService.host_add_money` (in `_apply_reward`).

**Flow:** `CollectionService.collected(def, first_time, loaded)` -> `ColdCaseService._on_collected()` on every PC: if this find was new and it completes a case -> `case_closed(case, loaded)` (the level shows a HUD message) -> on the host, if not loaded, `_apply_reward()`. A case can only complete once (its last missing find is new only once), so it pays once; loading a save emits `loaded = true` and pays nothing.

**Files:** see `features/cold_cases/README.md`. **Debug:** F3 "Cases" panel; cheats `case_close <id>`, `cases`.

### 6.19 Village (polar bear)

**Responsibility:** the polar bear who buys the team's ice at its stand at the pit's edge (to the right of the town), and Bearville, a small town past the pit rim that grows as ice is sold: a fire pit and paved town square in the middle, homes in two rings around it, an ice tower, a lodge and a great hall at their own spots, and tall buildings round and behind them, higher the deeper the ice: three storeys from Blue Ice up to 50 m skyscrapers and a stadium from Primordial Ice (Avery). Deeper ice pays more (the layer's value) and has its own colour, and each building is made of the deepest ice sold since the last one. Host authority for the buildings and the progress; the bear's trips are cosmetic, played on every PC from `building_added`. Does **not** change money (EconomyService pays) or packs.

**Flow:** E on the stand -> `EconomyService.request_sell()` -> host `_apply_sell()` -> `ice_sold(dollars, litres, best_rate)` (also from `host_sell_ice`, the bucket lift) -> `VillageService._apply_sale()` -> `_on_progress_applied()` on every PC -> `progress_changed` -> `VillageView` sends the bear (`BearTrip`) to build every time another 750 lbs of ice is stored toward the next building (`trip_lbs`, `VillageService.built_fraction()`), so it rises every few sales; once enough litres are sold `_apply_build(layer)` -> `building_added` finishes it. Building n needs `first_building_litres x building_growth^n` litres (500 L x 1.12^n, 41 buildings, about 430,000 L in all), and each layer of ice lets the bear finish only `buildings_per_layer[layer]` buildings (2 with surface ice, 11 with Firn, 17 with Glacier Ice, ... 41 with Primordial Ice; `VillageService.cap()`); at the cap the next building stops at `waiting_fraction` (75 %) until deeper ice is sold (litres are kept only up to that building's cost, BUGS B-029). So the town grows over the whole dig, not with money.

**Files:** see `features/village/README.md`. **Save:** section `village` (also sent to late joiners); not reset by a new pit. **Debug:** F3 "Village" panel; cheats `village_sell`, `village_build`, `village_finish`, `village_clear`, `village_visit`.

### 6.20 Museum (owl curator)

**Responsibility:** the owl's walk-in museum (Avery): a building on the snow past the pit rim, reached by a boardwalk from the camp deck. Every kind of find has a stand from the start ("?" until found): small finds on tables along the walls, medium finds on podiums, large finds on large stands down the middle, the giant final finds in the Giant Finds Hall at one end. Each stand has a label with the find's name, when and on which expedition it was first found, and its best quality. The owl announces each find it buys (the money is the find's bonus, paid by `SpecimenService`). Read-only view of `CollectionService`; moves when a pit of another size moves the rim.

**Look:** a European hall made of ice (Avery): `MuseumBuilding` puts together the pieces in `features/museum/look/`; `MuseumLight` makes them follow the time of day and gives the ice the colour of the expedition (`MuseumTint`).

**Shape:** a crescent along the pit's edge with the front door in its middle (Avery). Everything is planned in straight **hall space** (`MuseumLayout`, `HallShell`: halls run along -z, the pit on the -x side) and bent into **museum space** (door at the origin, +z to the camp) by the `HallBend` that `MuseumSite` makes from the pit's rim. To put something in a hall, use `Museum.bend().stand(position, facing)`, or hang it on `hall_anchor` / `giant_anchor` / `centre_anchor` (in front of the giant in the round end).

**Giant finds:** shown at the real size of their model when it fits `giant_room` (Avery: life-size), else shrunk to `giant_fit`. `GiantRows` stands them along both walls and makes the hall as long as they need. A giant model has its long side along x with its front toward +z, or its long side along z with its front at +z; then it stands sideways with its front toward the arch.

**Files:** see `features/museum/README.md`. **Debug:** F3 "Museum" panel; cheats `museum_visit`, `owl_say`. Screenshots: `tools/museum_shots.gd`.

### 6.21 Expeditions

**Responsibility:** which expedition the team is on (Avery: after you claim a pit's giant final find, a new expedition starts in a new location with a different giant find; the museum, Bearville, money and tools carry over; prestige is not built). Host authority for the expedition number, the giant find picked for it and the history. Starts new pits only through `PitService`.

**Flow:** claim the giant find -> Tab > Expedition > "Start expedition N" -> `ExpeditionService.request_next_expedition()` -> host `_apply_next_expedition()` (refused until claimed) -> `_on_expedition_applied()` on every PC -> `expedition_started` (new sky, banner) -> `PitService.request_new_pit()` -> host `host_start_pit()` takes `ExpeditionService.host_final_for_new_pit()` and `CollectionService.missing_ids()` and sends both with the seed -> `PitLayout.place(config, seed, wanted)` on every PC.

**Finds across expeditions (Avery: every regular find collected after 2 to 3 expeditions, never all in one):** `PitFindPlan` gives each pit at most `max_kind_share` (60 %) of the kinds, buries each kind at most once per pit (Avery: no duplicates in a level; slots with no unused kind stay empty until the catalog grows to about 150), buries kinds not collected yet first, and gives each layer at least its pool / `expeditions_to_find_all` spots. Giant finds are separate (Avery chose their own hall): one per expedition, unfound ones first, never the one just claimed.

**Files:** see `features/expedition/README.md`. **Save:** section `expedition` (also sent to late joiners); the pit section now keeps `final_id` and `wanted`. **Debug:** F3 "Expedition" panel; cheats `expedition_next`, `expedition_claim`, `expedition_missing`.

### 6.22 Caves

**Responsibility:** hidden caves in the pit ice, each with a chest (Avery). Where they are comes from the pit's seed (`CaveLayout`), so only the open chests are saved and synced. Each chest gives the next hidden upgrade the team doesn't own (never sold in the shop), then money. Caves start in Firn, avoid finds, mounds, the camp and the rim, and are carved by `PitSiteHazards` right after the level builds a pit (a loaded pit's ice already has them). The chest's warm light glows through the ice, so a cave can be spotted from a nearby tunnel.

**Flow:** E on a chest -> `CaveService.request_open(i)` -> host `_apply_open()` (`UpgradeService.host_unlock` or `EconomyService.host_add_money`) -> `_on_open_applied()` on every PC -> `chest_opened` -> `CaveView` opens it and shows the message. **Files:** see `features/caves/README.md`. **Debug:** F3 "Caves"; cheats `cave_list`, `cave_goto <n>`, `cave_open <n>`.

### 6.23 Cold

**Responsibility:** deep cold (Avery). Below 7 m the local player's warmth drains, faster deeper (about 3.5 minutes at 12 m, 90 s at 30 m without a jacket); jackets (stat `cold_drain`) slow it. Under 30 % warmth you walk slower and the screen frosts; at zero for 6 s you hurry back to camp. Warmth comes back above 7 m. At night a team with no jacket also loses warmth anywhere outside the tent (about 4 minutes from full), and freezing at night kills you (section 6.30). Warmth is part of the player's own body, like position: each PC runs `ColdMeter` for its own player, nothing is sent or saved. **Files:** see `features/cold/README.md`. **Debug:** F3 "Cold"; cheats `warmth <n>`, `cold_off`.

### 6.24 Cave-ins

**Responsibility:** cave-ins and support beams (Avery). Host authority. Every 5 s the host checks each player: 7 m or deeper, ice roof within 3.2 m above their feet (a tunnel or cave, never the open pit), no beam within 5 m and not next to a find. 7 % chance per check (about once every minute and a bit under a roof), then 45 s cooldown for that player. The warning lasts 12 s: cracks spread over the roof and walls, creaks speed up, bits of ice fall, and a card says what to do and how long is left. A beam within reach ends it at once. Otherwise ice blocks fall for 2.8 s; whoever is under them is held in place and sees them pile up, the screen goes black, and rubble ice (a 1.5 m ball) fills the spot on every PC through `PitTerrain.fill_shape`. Everyone caught dies: crushed within 0.8 m of the spot, buried and suffocated in the rest (section 6.30); in co-op they also lose half their pack. Beams are a synced list `{pos, height}` like ladders.

**Flow:** host `_process` -> `CaveInCollapse.host_start()` -> `_apply_warning()` (`warned`) -> `host_step()` counts down -> `_apply_settle()` (`settled`) or `_apply_fall()` (`falling`, who is trapped) -> `_apply_collapse()` (`collapsed`) -> `_apply_caught()` (`caught(peer, cause)`, the caught player's PC ends their game). The countdown runs in `_process`, so it stops while the game is paused. Beams: a blueprint (`BeamKinds`: upgrade, count, roof) filled with ice -> `host_build_beam(feet, height)` -> `_apply_build_beam()` -> `_on_beams_applied(list)`. **Files:** see `features/cave_ins/README.md`. **Save:** section `cave_ins`. **Debug:** F3 "Cave-ins"; cheats `cave_in`, `cave_in_risk`, `cave_ins_off`, `beams_clear`.

### 6.25 Automation (Ice Robots, Hoppers, conveyor lines, blueprints)

**Responsibility:** digging and selling ice without the player (Avery). Host authority for robots, hoppers, belts, Block Compactors and Trading Chutes, as many of each as the team builds from blueprints (`features/blueprints/`). Runs only while the game runs, wherever the players are.

**How it works:** a robot stands at a spot inside the rim (not under the deck). Host `_process` adds work at `litres_per_second / layer_value ^ 0.5`; every 0.15 m of work it cuts a bite through `IceService.host_machine_carve` (an upright capsule, `CarveOp.ROBOT_TIER`, no impact), broadcast like a tool chip. `ROBOT_TIER` cuts every layer but `PitRules.is_protected` refuses points inside `shell_boxes` (each find's box grown by 0.3 m), so a cube of ice stays around every find and the robot goes on past it. It stops 0.4 m above the ice's underside. Its ice goes to its bin (400 L). It launches up to 25 L every 1.2 s to the nearest hopper with room (`HopperService.host_target`); that hopper receives it after the flight time and every PC animates the arc. Nothing sells by itself (Avery): a hopper holds its ice (HOLD) until a player takes it (E, into the pack), or, when its belts reach a compactor, a Trading Chute or the bear shop (LINE, set automatically), releases 40 L loads that ride its line for length / speed seconds. `ConveyorBelts.retrace` traces every line with `AutomationLine.trace_network`: hoppers first, then each compactor's blocks; a connected line claims its belts, and only connected lines set which way a belt's arrows point. At a compactor `ConveyorService._apply_press` makes 200 L blocks worth 1.5x (plus `block_price` upgrades and operator bears): they ride the compactor's own line to a chute or the shop if it has one, otherwise they stack up (`stock`, up to `compactor_stock_litres`) for a hauler or E. Chutes and the shop buy what arrives (`_apply_sale`). Full hoppers -> robots stop launching -> full bins -> robots stop digging. Every machine and belt starts as a paid blueprint (`BlueprintService`, kinds from `AutomationKinds`) filled with ice from the pack. At night a hopper only releases when `AutomationWork.works` says so (the lighting system sets the rule).

**Line machines** (`LineMachineService`): every load is an `IceLoad` batch `{form, layer, litres, value, raw}`, so ice keeps its pit layer from the hopper on (`HopperService` and the compactors store it by layer; a block pressed from mixed ice counts as its shallowest layer). Splitter, sorter, silo and polisher are both the end of a line and the start of one: their belts out are sources `"<key>/<n>"` in `trace_network`, numbered in the order they were laid *starting at the machine*, and no other machine sends ice up such a belt. A splitter gives its belts turns and skips one that is full; a sorter holds ice whose belt is full or missing. The polisher takes blocks only (6 s per block, value x1.5); a block of layer `clear_min_layer` (Blue Ice) or deeper becomes clear ice. While the team has an artist, the polisher keeps up to `artist_reserve_litres` of clear ice back for it.

**Flow:** `request_pick_up / request_empty_bin` (robots), `request_take(id)` / `names.request_rename(id, name)` (hopper), `request_remove_belt / request_take_blocks(id)` (conveyor), `BlueprintService.request_place / request_fill / request_cancel` -> `_apply_*` -> `_on_*_applied`. A full blueprint calls its kind's `build`: `RobotService.host_build`, `HopperService.host_build`, `ConveyorBelts.host_build_belt / host_build_compactor / host_build_chute`. Ticks: `_apply_dig`, `_apply_launch`, `_apply_catch`, `_apply_release`, `_apply_arrive` -> `_apply_press` or `_apply_sale`. Cross-service calls are `host_*` (`HopperService.host_target`, `host_catch_later`, `host_add`, `host_add_to`, `ConveyorService.host_ride`, `host_line_room`, `host_take_blocks`). **Files:** see `features/automation/README.md`, `features/blueprints/README.md`. **Save:** sections `robots`, `hopper`, `conveyor`, `line_machines`, `blueprints` (ice in the air or on belts is not saved; older one-hopper saves load through `AutomationSaves`). **Debug:** F3 "Ice robots", "Hopper", "Conveyor line", "Line machines", "Blueprints"; cheats `give_line_machines`, `machine_here <kind>`, `machine_ice <id> <litres> <layer> [block]`, `give_automation`, `robot_here`, `robot_dig`, `robot_speed`, `hopper_here`, `hopper_rename <n> <name>`, `compactor_here`, `chute_here`, `hopper_take`, `belts_clear`, `line_status`, `blueprints_build`, `blueprints_fill`, `blueprints_cancel`, `blueprint_prices`.

### 6.26 Workers (bear workers)

**Responsibility:** bears hired from Bearville (Avery). Host authority for the bear list `{role, spot, top, dig_y, done, unpaid, outfit, marked, pile, pile_value, beam, hopper_id}`, hiring, wages, roles, dig marks and hauler trips. **How it works:** `WorkerCrew` (base class of `WorkerService`): hiring needs `igloos_needed` igloos in Bearville (`VillageService.count_built`) and costs `hire_cost * 2^bears`; at every sunrise of the day and night cycle (section 6.29; every `day_seconds` if there is no clock) each bear is paid `daily_fee` (`_apply_pay_day`) or stops until the next one. A Digger takes the oldest dig mark (`WorkerMarks`, right-click the ice) or the nearest free sector (`WorkerSectors`) and bores it with the robot's math (`RobotBore`, its own `AutomationConfig` in `data/workers/bear_dig.tres`) through `IceService.host_machine_carve`; before a bite under a deep unbraced roof it stands a beam (`CaveInService.host_place_bear_beam`). With a paid hauler its ice piles up beside it (`pile`), otherwise it goes to `HopperService.host_add` or `EconomyService.host_sell_ice`. Bears that walk follow a path from `WorkerPaths` through open air only (BUGS B-040): `WorkerFloors` reads each 0.5 m column of the ice top down into floors (ice, the camp deck and boardwalk, the snow outside, walk surfaces such as bridges from `set_walk_surfaces`) with at least `path_headroom` of air above, so a bore's bottom, a landing and a tunnel floor are all places to stand and the inside of the ice never is; A* walks between floors of neighbouring columns up to `path_max_step`, and a taller climb is a ladder only where the lower column is open air past the higher floor and the ladder's own line is clear (a new one costs extra and is stood when the bear reaches it; standing ladders are walked as they are). With no way through open air there is no path: a hauler skips that source for a while, a digger waits and looks again. A Digger digs a staircase of ladders (`WorkerStairs`): stages `stair_stage_height` tall, each `stair_shift` across from the last and turning a quarter, cut with ball bites that never reach the landing above, and a ladder stood in each finished stage (`WorkerBuilds.host_stair_ladder`); over open air (a player dug under it, or a tunnel) it climbs down to the floor first (`WorkerStairs.settle`, BUGS B-041). An unmarked Digger (`WorkerDiggers`) instead takes the nearest find nobody else has (`WorkerFinds.nearest`) and digs the columns of `WorkerFinds.plan` (a staircase of ladders beside it from the top, then a ring around it and its top, all `ROBOT_TIER` so the 0.3 m shell stays), walks to camp, waves and tells the players; `request_guide` (E on it) walks it to the find, and when the find is freed it takes the next one. A Hauler (`WorkerHaulers`) picks a source with `WorkerSources` (Avery 2026-12-22: digger piles, blocks at compactors whose belts don't already sell them, sawn blocks on the floor; never robots or hoppers), walks there from where it stands, standing ladders on the way (`MachineService.host_place_bear_ladder`), picks up (`WorkerSources.host_load` -> `WorkerCrew.host_take_pile` / `ConveyorService.host_take_blocks` / `IceBlockService.host_take_by_bear`) and walks home. `WorkerRoutes.plan` makes both walks: home is the bear shop, the hopper picked for it (`hopper_id`, `WorkerService.haul_hopper`, digger ice only; if that hopper is full the ice is sold), or the bucket lift when the source, the bucket and the whole way between them are at least `lift_min_depth` down. At the bucket it waits while the bucket is away, tips its load in (`MachineService.host_load_bucket`) and stays down there. Between trips it has a rest (`WorkerHaulers.rests`: where it handed in, where it waits): it strolls to its waiting spot and the next trip starts from there, so it never jumps (BUGS B-047). Operators set `ConveyorService.extra_multiplier`. The Artist (`WorkerArtist`, one per team, needs the Bear Artist upgrade) stands at an Ice Polisher with clear ice, takes `sculpture_litres` of it (`LineMachineService.host_take_clear`) and carves for `sculpt_seconds`; the finished sculpture waits beside the shop (up to 3) until a player sells it (`request_sell`) or puts it up in Bearville (`request_put_up`, 8 spots, kept across pits). **Flow:** E on the job board or right-click a bear -> `BearRoster` (Hire -> `request_hire`) -> `request_assign(index, role)` / `request_haul_to` / `request_dismiss` -> `_apply_*` -> `_on_bears_applied(list)`; right-click the ice -> `WorkerMarks.request_mark` -> `_apply_mark` -> `_on_marks_applied`; trips: host `WorkerHaulers._apply_start / _apply_ladders / _apply_pickup / _apply_deliver` -> `_on_trips_applied`; finds: host `WorkerDiggers._apply_take_find / _apply_dig / _apply_walk`, E on a waving digger -> `request_guide` -> `_apply_guide` -> `_on_jobs_applied`. **Files:** see `features/workers/README.md`. **Save:** section `workers` (bears, marks and diggers' find jobs; trips aren't saved). **Debug:** F3 "Bear workers" (piles, trips, finds, marks); cheats `bear_hire`, `bear_role`, `bear_payday`, `bear_mark <x> <z>`, `bear_haul_to <n> <shop|hopper number>`, `bear_dig_find <n>`, `bear_guide <n>`, `bear_route <x> <z>`, `bear_floors <x> <z>`.

### 6.27 Milestones (pit depth)

**Responsibility:** how deep the team has dug in this pit and which depth milestones that reached (Avery). Host listens to `IceService.carve_applied`, keeps the lowest point cut, and sends it to every PC each 0.5 m or at a milestone (`_apply_depth` -> `_on_depth_applied`). `UpgradeService._apply_buy` refuses an upgrade whose `min_depth` is deeper (`depth_allows`); the shop and tech tree show "Dig N m". **Files:** see `features/milestones/README.md`. **Save:** section `milestones`. **Debug:** F3 "Milestones"; cheat `depth_reach <m>`.

### 6.28 Headlamp

**Responsibility:** light deep in the pit (Avery: you shouldn't see more than a few metres down, finds should be a surprise found with the scanner, and an upgrade or two should give you lights). The ice shader keeps sunlight out of the deep pit and hides whatever is more than a few metres behind ice (section 6.1, pass 4). Below 1 m the local player gets a faint glow (2.5 m); the **Headlamp** ($500) adds a 7 m beam where you look, the **Miner's Lamp** ($5,000, after the Headlamp) a wider 14 m beam. Lamp upgrades are team upgrades (stat `headlamp`); the lights themselves are part of each player's own view, like warmth: each PC runs `Headlamp` for its own player, nothing is sent or saved. **Files:** see `features/headlamp/README.md`. **Debug:** F3 "Headlamp"; cheat `lamp <0-2|auto>`.

---

### 6.29 Day and night

**Responsibility:** the time of day (Avery: 12 minutes of day, then 12 minutes of night). The host owns one number, `elapsed` (seconds of play since the first sunrise of the save); every PC advances its own copy each frame and the host sends its time every 10 s, so the clocks stay together without a message per frame. A day starts at sunrise ("Day 3" = the third sunrise); a new game starts a minute after sunrise. Light changes over 2 minutes of twilight around sunset and sunrise. **Look:** each expedition site's sky, fog and sun are the daytime look; the sun swings across the sky (as high as the site's sun at noon, low and orange at the ends), and at night a dim blue moon stands opposite it, the sky and fog go dark blue, the glow inside the ice dims (`sky_light`) and four lanterns light the camp. The Headlamp's lights come on anywhere when it is dark. **Gameplay:** bears are paid at sunrise (section 6.26). Nights are deadly without a jacket and everyone can sleep through them in the tent (section 6.30). **Flow:** cheats -> `request_set_time` / `request_set_speed` -> host `_apply_*` -> `_on_time_applied` on every PC; a jump fires no sunrise (no double pay). **Files:** see `features/daynight/README.md`. **Save:** section `day_night` (older saves start on a fresh morning). **Debug:** F3 "Day / night"; cheats `time <dawn|noon|dusk|night|midnight|seconds>`, `time_speed <x>`.

### 6.30 Death and sleeping

**Responsibility:** dying and sleeping (Avery: during the night a player without a jacket risks death; ice collapsing on or around you kills by suffocation or injury; death ends the game and you restart from the most recent save; you can sleep through the night in the tent with E on a sleeping bag). **Killers:** `ColdMeter.froze_to_death` (freezing on a night without a jacket, section 6.23) and `CaveInService.caught(peer, cause)` (section 6.24). **Death** belongs to the player's own body like warmth: each PC keeps `PlayerDeath` for its own player, nothing is sent or saved. Alone, death holds every save (`SaveService.hold_saves`) and pauses the game behind the game-over card; "Load last save" reloads the level, which loads the save file. Saves happen every 2 minutes, when a find is freed, on quit, and when you sleep through a night. In co-op the host's save is everyone's, so a dead player wakes up at camp instead (DECISIONS 2026-12-20). **Sleeping:** host authority for who is in the bag. From 90 s before sunset and all night, E on the bag fades the screen dark and asks to sleep; once every player is in (alone: at once) the host jumps the clock to sunrise as a fresh sunrise (a new day, bears paid), saves, and everyone wakes up warm. **Flow:** `SleepService.request_sleep(on)` -> `_apply_sleep()` -> `_on_sleepers_applied(list)`, then `DayNightService.host_skip_to_sunrise()` -> `_on_skip_applied()` and `_on_slept_applied(day)` on every PC. **Files:** see `features/survival/README.md`. **Save:** nothing new (a loaded game starts with everyone awake). **Debug:** F3 "Survival"; cheats `die <cause>`, `sleep`, `wake`.

### 6.30 Saw lines and ice blocks

**Responsibility:** saws cut where the player draws (Avery 2026-12-19: "the player must cut large chunks into smaller pieces to be able to sell them"). **How it works:** with a saw held, `SawDrawer` adds the point under the crosshair every 4 cm while the tool button is held (one target only: the pit or one block), shows the line on the ice, and on release plays saw strokes for `length / saw_speed` seconds before calling `SawService.request_saw_line`. The host checks the tool, length and speed, straightens the line (`SawLine.simplify`) and sends it to every PC. Points of the line that dipped into older grooves are lifted back to the surface (`SawLine.flatten`), and a line into the pit that ends within 15 cm of a groove or hole is stretched to meet it (`SawLine.snap_ends`). Each straight piece becomes a groove (`SawSlot`, 9 cm wide, from just above the line to one flat bottom `saw_depth` below the median depth of the line as drawn, straight into the average surface; BUGS B-042). In the pit, `PitBlockFinder` then looks up to 1.2 m around the cut, only between the surface and the cut's bottom: any piece of ice touching the grooves that is walled in on every side is taken out and becomes an `IceBlock` (its own small grid in pit space), as if levered off its bed. Pieces stay in the pit if they reach the search box's edge, rock, a camp post, ice too hard for the saw or the soft ice around a find. Scraps up to 12 cm thick left beside the grooves are swept up (`PitSliverSweep`). Every freed block that fits goes straight into the sawing player's pack at 1.25x the value of chipped ice (`IceBlockService.host_collect`, Avery 2026-12-20); the rest drop straight down onto the pit or another block and E puts one in the pack once there is room. A block bigger than a whole pack must be sawn (or chipped) smaller; every cut or chip splits a block into its separate pieces with new ids (`IceBlockSettler` drops them). The groove itself is sawdust (lost); pieces up to 3 L and the swept scraps go into the pack as crumbs. **Flow:** `SawService.request_saw_line` -> `_apply_saw_line` -> `_on_saw_applied` (every PC: same grooves, same blocks, same ids); `IceBlockService.request_pick_up` / `request_chip` -> `_apply_*` -> `_on_removed_applied` / `_on_chip_applied`. Grooves are announced to finds and effects through `IceService.announce_carve` as beam ops with a `sweep`. **Files:** see `features/sawing/README.md`. **Save:** section `ice_blocks` (older saves: none). **Debug:** F3 "Saw" (lines cut, last cut's time, blocks, drawer state); cheats `saw_square [side] [tool]`, `saw_split <id> [tool]`, `blocks_list`.

### 6.31 Tool rack

**Responsibility:** taking tools off the hotbar (Avery 2026-12-20: "edit their inventory and remove tools. They can either delete the tool or put it in [storage] ... like a tool rack. Or they can sell it back to the tool shop"). Tools belong to the team (section 6.3), so the rack does too: `ToolRackService` keeps the list of owned tools hung on it, and `ToolUser.owned_tools()` (the hotbar, number keys, wheel) leaves those out. Selling pays `sell_back_ratio` (50 %) of the tool's shop price; deleting pays nothing. Both give the tool's unlock upgrade back (`UpgradeService.host_revoke`), so the shop sells the tool again at full price; upgrades bought after it stay owned. Starter tools (the toothpick) are free, so they can only be stored, and the hotbar always keeps one digging tool (not a heat tool, not a saw) so nobody is left unable to dig. The rack stands beside the tool shop table (its child, so it moves with the shop) and shows the stored tools on pegs; E on it opens `ToolRackPanel` (Delete asks once more). **Flow:** `ToolRackService.request_store / request_take / request_sell / request_delete` -> `_apply` (host: `refusal()` checks, money via `EconomyService.host_add_money`) -> `_on_rack_applied` (every PC) and `UpgradeService._on_revoke_applied`. **Files:** see `features/tool_rack/README.md`. **Save:** section `tool_rack` (older saves: an empty rack). **Debug:** F3 "Tool rack"; cheats `rack_store <id>`, `rack_take <id>`, `tool_sell <id>`, `tool_delete <id>`, `rack_open`.

### 6.32 Building and Decor

**Responsibility:** what the team builds around camp (Avery: lampposts so machines keep working at night, boards over holes that flip up like a trap door, a bridge from the middle platform to the edge, and decor for camp and Bearville). Host authority for one list of pieces `{id, pos (world), yaw, open, length}`, synced whole. **Flow:** build menu card -> a blueprint (`BuildingKinds`: upgrade owned, under the limit, `BuildingService.spot_for` says it fits: a cover needs a hole under it, a bridge starts on the deck) -> filled with ice -> host `host_build` -> `_on_pieces_applied` on every PC -> `pieces_changed` -> `BuildingView` rebuilds. E on a cover (the hole or the raised planks) -> `request_toggle`; X on any piece -> `request_remove`. A new pit drops covers, bridges and anything that stood on the old pit's ice. **Night:** `NightLight.works_at_night(spot)` is true by day or within a light's radius across the ground (camp lanterns `lantern_work_radius`, lamps `light_radius` x stat `lamp_radius`, campfires); the level sets it as `AutomationWork`'s rule, which every machine tick asks. Robots also check Robot Floodlights. Operator bears only boost a compactor, so a compactor that pauses pauses them. **Files:** see `features/building/README.md`. **Save:** section `building`. **Debug:** F3 "Building"; cheats `build_list`, `build_here`, `build_toggle`, `build_clear`, `lit_here`.

### 6.33 Visible upgrades

**Responsibility:** making upgrades show in the world (Avery: "anything that would make sense to have it be a visual upgrade"). `UpgradeLooks` keeps a prop at a named anchor for each owned upgrade in `data/upgrade_looks/upgrade_looks.tres`; it listens to `stats_changed`, which also fires after a save or a join loads the owned list, so existing saves get their looks. Systems whose own models change (museum glass cases, robot floodlights) do it themselves from the same signal. Adding a look: a prop in `core/prop_kit*.gd` (if new) and one entry. **Not done here** (other threads own those models): bear claws and sledges on the bears, hydraulic press / polisher on the Block Compactor. **Files:** see `features/upgrade_looks/README.md`. **Debug:** F3 "Upgrade looks"; `unlock_all_upgrades`; `tools/upgrade_look_shots.gd`.

### 6.34 Speed test (dev tool)

**Responsibility:** catching new lag before Avery does. `SpeedRunner` loads the pit level with a fixed seed and its own save folder, plays each place in `PLACES` (camp, digging, deep pit, beside a find, Bearville at night, a busy factory) for the same number of physics steps, and `SpeedProbe` times the game's own work in every frame and, with a graphics card, the whole frame. It uses cheats and `host_*` calls like the other dev tools; no game system knows about it except `PitSiteDebug`, which registers the cheat.

**What to trust:** without a graphics card only the game's work (against runs on the same computer) and the counts (triangles, draw calls) are recorded, never frame rates. Details, metric names and how to add a run: `features/speed_test/README.md`. Run `tools/speed_test.sh "What changed"` after every big change.

### 6.35 Environments (art, not in play yet)

**Responsibility:** what each of the five environments looks like. An `EnvironmentLook` holds the names, colours, sky and finds; an `EnvironmentLayout` says which piece stands where; `EnvironmentSet` builds it and `EnvironmentMaterials` colours it. Looks only: no game state, no collision. No game system uses it yet, so there is no debug panel or cheat; `tools/environment_shots.gd` shows every set. When a system starts to use it, that system adds its panel and cheats.

**Lost cities (Avery: not the same city in five colours):** each has its own ground, plan and landmark. Tidehold is a harbour with a canal and a trade ship, Mosswick a forest village round a giant tree with homes in it, Sunspire a stepped temple with a palace on top, Emberhall a fortress across a lava river, Rosehaven a rose palace at the end of an arcade. `EnvironmentSet.set_lit(false)` is how a city is first found: dark windows and lamps, snow drifts, wrecks and rubble, and nobody there but the lost bear, so nothing distracts from digging it out (Avery). The townsfolk (`bears/folk_1..3`) wait for the ending, when they return. `set_lit(true)` lights it for the ending, which is not built yet. The city is the finale: it lies below the giant's chamber, which is why that chamber is small.

### 6.37 Hearthstar

**Responsibility:** a star broken into five pieces, one in each environment's lost city (Avery). `HearthstarService` keeps which pieces the team has (host authority, saved, kept across expeditions); `HearthstarStand` shows them in a frame across from the museum's front door and lights the star up once it is whole. The owl announces each piece.

**Flow:** `request_take_piece(index)` -> host `_apply_take()` -> `_on_found_applied()` on every PC -> `piece_taken(index)`, and `completed()` with the last one. `index` = 0 to 4 in expedition order.

**Must NOT:** know where pieces lie (the lost cities will call `request_take_piece`). **Files:** see `features/hearthstar/README.md`. **Debug:** F3 "Hearthstar"; cheats `hearthstar_piece <1-5 | all>`, `hearthstar_reset`.

### 6.39 Crash reports

**Responsibility:** knowing what went wrong on a player's PC. While an exported game runs, `user://crash_reports/running.txt` exists; closing the game removes it. If it is still there at the next start, the last session crashed or was killed: `CrashReports` writes `crash_<date>.txt` with the game version, Windows version, graphics card, the errors and the end of that session's log, and the title screen shows a card that opens the folder. The Windows user name is taken out of paths. Nothing is sent anywhere.

**Not in the editor:** the Stop button there looks like a crash, so nothing is watched. Two copies of the exported game on one PC share the marker, so the second one shows a false notice.

**Logs:** Godot writes `user://logs/godot.log` and keeps the last 10. `project.godot` flushes every line (nothing is lost in a crash) and tracks GDScript call stacks in release builds, so errors say which line they came from.

**Debug:** F3 "Crash logs" panel; cheats `crash_report`, `crash_folder`. Numbers in `data/crash_reports/crash_config.tres`. Tests: `tests/crash_reports/`.

### 6.38 Audio
- **Purpose:** the game's sounds, on each PC by itself. Nothing is networked or saved: every PC already gets the signals (a carve, a sale, a robot's shot), so each plays its own.
- **Listeners** (`DigSounds`, `Footsteps`, `CampSounds`, `MachineSounds`, `BearSounds`, `Ambience`, `InterfaceSounds`) hear signals or look at what is running and call `Sfx` or `SoundLoops`. `PitSiteAudio` makes them. Gameplay code knows nothing about sound, except the few `step_sound` metas and a tool's `hit_sound` / `motor_sound`.
- **`Sfx`** (static, not an autoload) plays one-shots: nothing is made if the sound is out of earshot, played a moment ago (`min_gap`) or already has `max_voices` going. **`SoundLoops`** keeps hums going while someone calls `hold()`, the nearest 10 only.
- **Buses:** Master (limiter) with Effects (echo that grows with depth), Ambience and Interface. The settings sliders are main, effects (also Interface) and wind.
- **Rule:** creaking ice only ever means a cave-in, so the pit's background never creaks.
- **Files:** Ogg Vorbis, mono, `assets/audio/<group>/<id>_<n>.ogg`; sources in CREDITS.md.
- **Debug:** F3 "Sound" panel; cheats `sound <id>`, `sound_counts`. `tools/sound_tour.gd` films parts of the game with their sound.

### 6.36 Guide (the first 30 minutes)
**Responsibility:** the next goal on screen, the polar bear that leads the first dig, and a hint the first time each new thing turns up. **Read-only:** it measures the services' state and changes none, so it has no save section and no RPCs. Which hints a player has seen is a setting of theirs (`GameSettings`).
**Debug:** F3 "Guide" lists every goal with done / to do, the hint queue and where the bear is going. Wrong goal? Look at `GuideFacts.is_done()`. See `features/guide/README.md`.

## 7. Coding conventions

- **Style:** follow the official GDScript style guide: `snake_case` files, functions and variables; `PascalCase` classes and nodes; `CONSTANT_CASE` constants.
- **Typing:** static types on everything. Project settings will set "Untyped Declaration" and "Unsafe *" warnings to **Error**.
- **Script layout order:** `class_name`, `extends`, `##` doc comment, signals, enums, constants, `@export`s, public vars, private vars (`_name`), `@onready`, built-in callbacks (`_ready`, `_process`), public methods, private methods.
- **Signals** are named in past tense (`money_changed`, `specimen_freed`). Connect them in code in `_ready()`, not in the editor, so connections are searchable.
- **Node paths:** use `%UniqueName` or `@export` references. Never `get_node("../../..")`.
- **No magic numbers:** constants or Resource fields.
- **Errors:** use `assert()` for programmer mistakes and `push_error()` + `Log.error()` for runtime problems. Never silently ignore a failure.
- **IDs:** use `StringName` ids (`&"ice_pick"`) defined in the Resource, never display names.
- **Tests:** pure logic (economy math, stat math, carve volume math, save migrations) must have tests in `tests/`. Framework: a small built-in runner (`tests/run_tests.gd`, no plugin). Run all with `tools/run_tests.sh` (several files at once, each with its own save folder; `tools/run_tests.sh economy` runs only matching files), or in one game: `godot --headless --path . -s res://tests/run_tests.gd -- economy`. A test that needs the pit level extends `LevelTest` and calls `open_pit()`. Integration tests in `tests/integration/` play the loop through the real level.
- **Git:** small commits, one concern each. Message format: `[system] what changed` (e.g. `[economy] round sell price down`). Every bug fix commit references its entry in `docs/BUGS.md`.

## 8. Living records

| File | Purpose |
|---|---|
| `docs/ARCHITECTURE.md` | This doc. Update section 5 with every feature |
| `docs/DECISIONS.md` | Short log of technical decisions and why (e.g. "Chose custom marching cubes over Voxel Tools because ...") |
| `docs/BUGS.md` | Each notable bug: symptom, cause, fix, file. Becomes our "we've seen this before" knowledge base |
| `features/<system>/README.md` | That system's section, next to its code |
| `CLAUDE.md` | Rules for AI assistants so every coding session follows this architecture |

## 9. Godot version policy

We pin to **Godot 4.7.2**. When a new Godot version comes out: upgrade on a separate branch, run tests and a playtest, check plugin (GodotSteam, test framework) compatibility, then merge and record it in `DECISIONS.md`. Never upgrade mid-milestone unless it fixes a bug that blocks us.

## Change log

| Date | Change |
|---|---|
| 2026-12-31 | PRs 68 to 77 combined; the stadium's players and fans have the realistic bears' body (`BearSkin.still()`, `PolarBear.paw()`) |
| 2026-12-31 | Giant finds stand in the museum at real size, and their hall grows to fit them (Avery; section 6.20) |
| 2026-12-31 | Life-size giant finds in a smaller chamber; the five lost cities rebuilt as five different places, dark until lit (Avery; section 6.35) |
| 2026-12-31 | The Hearthstar's stand in the museum (section 6.37), and room for 125 finds and the giants |
| 2026-12-31 | The museum curves along the pit's edge and its ice changes colour with the expedition (Avery; section 6.20) |
| 2026-12-30 | Art for the five environments: 84 new finds, the Ember Dragon, land, town extras, lost cities and lost bears, not in play yet (Avery; section 6.35) |
| 2026-12-26 | Bearville's tall buildings and stadium (Avery): higher the deeper the ice, windows lit at night, a working clock; the bear walks lanes between the rings (section 6.19) |
| 2026-12-26 | Realistic bears (Avery): workers, artist and families share the trader's body, layered fur, fitted clothes, knees, blinking and looking around (section 5, "How bears look") |
| 2026-12-26 | Sound: digging, tools, steps, selling, finds, machines, bears, wind and menus; effects and wind volume sliders (section 6.38) |
| 2026-12-26 | The trader's arms move: shoulders and elbows cut from its one-piece Tripo model (`tools/bear_rig/`) |
| 2026-12-26 | Speed and cleanup: cheaper chips (BUGS B-070, B-071), faster new pits, `tools/run_tests.sh` and `LevelTest`; `pit_store.gd`, `pit_meshes.gd` and `bucket_lift.gd` split off |
| 2026-12-26 | Backup saves, crash reports (section 6.39), Windows build script |
| 2026-12-26 | Better-looking tools and machines, built in code with `MeshForge` (`core/look/`), one mesh and one shared material each; power tools point forward in the hand |
| 2026-12-26 | The museum is a European hall made of ice (Avery; section 6.20) |
| 2026-12-25 | Bears walk without sliding (`BearGait`), climb ladders, turn smoothly; the trader's legs move (`BearSkin`) |
| 2026-12-25 | Model lab dev tools: web viewer of every model, before and after pictures, paw-step charts (`tools/model_lab/`); worker bear clothes moved from `WorkerView` to `WorkerOutfit` |
| 2026-12-25 | Speed test and speed tracker page (Avery; section 6.34) |
| 2026-12-22 | Belt Splitter, Storage Silo, Sorter, Ice Polisher and clear ice; the bear artist and its sculptures (Avery; sections 6.25, 6.26); ice on belts carries its layer |
| 2026-12-22 | Haulers take ice only from diggers, unconnected compactors and the floor (Avery), use the bucket lift deep in the pit, and walk between trips instead of jumping (section 6.26); `WorkerSources` and `WorkerRoutes` split out of `WorkerHaulers`; the builder bear leaves every 750 lbs |
| 2026-12-22 | Cave-ins: 12 s warning and a visible collapse; control tips switch, warmth meter above the tips; Bearville lampposts spread out and posters on the lodge and lampposts (Avery; sections 6.19, 6.24, 6.33) |
| 2026-12-21 | Everything in the build menu is placed the same way: a blueprint that follows the mouse, a click, ice from the pack (Avery; sections 6.13, 6.17, 6.24, 6.25, 6.32); hole covers close again (B-053) |
| 2026-12-21 | Hoppers have names players can change, and each hauler brings its ice to the hopper picked for it (Avery; sections 6.25, 6.26); `HopperList` split out of `HopperService` |
| 2026-12-20 | Late tools (Steel Pickaxe on) put less ice in the pack per hit (`pack_share`, DECISIONS 2026-12-20) |
| 2026-12-20 | Tool rack beside the tool shop: store tools off the hotbar, sell them back for half price or delete them (section 6.31) |
| 2026-12-20 | Saw grid cuts: every closed cell pops out, scraps swept up, freed blocks go straight into the pack; no more 40 lbs carry limit (BUGS B-042, section 6.30) |
| 2026-12-20 | Building & Decor category, lampposts and the night pause, hole covers, bridges, decor, visible upgrades, 10+ upgrades in every category (sections 6.32, 6.33) |
| 2026-12-20 | Many conveyor systems (Avery): hoppers, Block Compactors and the new Trading Chute built from paid blueprints filled with ice (`features/blueprints/`), belt build flow with no N key, arrows fixed (B-043), blocks 1.5x, the bear's stand moved to the pit's edge (sections 6.19, 6.25) |
| 2026-12-20 | Bearville: 41 buildings in three rings, about 6 per ice layer, 500 lbs a trip, no banked ice past the waiting building (BUGS B-029) |
| 2026-12-20 | Death and sleeping (Avery): nights without a jacket and cave-ins kill, game-over card back to the last save, sleeping bag in the tent sleeps the night away (section 6.30) |
| 2026-12-19 | Saws cut drawn lines; closed shapes pop out as ice blocks that must be sawn under 40 lbs to carry and sell (section 6.30) |
| 2026-12-18 | Dug space inside a mound shows through the mound's ice too (`PitDugMap` scans from the mound's top, BUGS B-026) |
| 2026-12-15 | UI pass (Avery): Lilita One + Quicksand, shared style and menu theme, stats card, keycap prompts, changing hints, F1 / Settings controls list, B build menu, icon hotbar, bear list, signs that fit and show when close (section 6.9, map rows under "UI pass") |
| 2026-12-15 | Day and night cycle: 12 min day, 12 min night, moving sun, moon, camp lanterns, HUD clock, bears paid at sunrise (section 6.29) |
| 2026-12-15 | Dug ice under the surface shows through the ice again, fading with depth (`PitDugMap`, ice shader pass 5) |
| 2026-12-11 | Dark pit: ice hides what's a few metres behind it and the deep pit gets very little sunlight; Headlamp and Miner's Lamp upgrades (section 6.28) |
| 2026-12-09 | Hidden caves with chests and hidden upgrades, cave-ins and support beams, deep cold and jackets (sections 6.22 to 6.24); co-op from the title screen with a version check; Bearville waits for deeper ice |
| 2026-12-09 | Expeditions (section 6.21): new site and giant find after each claim, pits favour finds not collected yet; the find board became a walk-in museum with tables, podiums, large stands, labels and a Giant Finds Hall (6.20) |
| 2026-12-09 | Code quality check after PR 19: chamber and surroundings share one rock-body builder, tool swing animations are a named enum (`ToolDefinition.Motion`) |
| 2026-12-09 | Late-game tools: Hand Saw, Ice Auger, Chainsaw, Mining Laser, Blowtorch, Steam Lance, Thermal Lance; beam (capsule) chips; `rank` vs `tier` |
| 2026-12-08 | Bearville is a small town (fire pit, town square, ice tower, lodge, great hall, 18 homes) and grows with litres of ice sold |
| 2026-12-08 | Deep pit: 42 m of ice in 7 layers, rim widens 50 % going down, dig through the floor into the chamber with the life-size final find (4 placeholder models), save schema 4 |
| 2026-12-08 | Cleanup pass: single-block leftovers and dead code removed, `pit_volume.gd` and `pit_site.gd` split (`PitRegion.from_volume`, `PitCutShape.fill`, `pit_site_debug.gd`, `pit_player_gear.gd`), new pack / rumor / scanner tests |
| 2026-12-08 | Pit round 5: title screen, settings (graphics levels), pit sizes, find spacing by layer, final find slot, cheaper ice shader, ladder descent, find board fix |
| 2026-12-08 | Polar bear's ice stand replaces the sell crate; Bearville, the igloo village it builds in each layer's ice colour (section 6.19); the owl curator's museum around the find board (section 6.20) |
| 2026-12-08 | Tripo camp art: tent, shop table, mountains; bear stand, polar bear and owl models for the village |
| 2026-12-08 | 12 new Tripo finds across all 7 layers and the first giant final find (Sunken Cathedral, `is_final`) |
| 2026-12-07 | Steam lobbies: host on Steam, invite friends, join friends (test App ID 480) |
| 2026-12-07 | Pit round 3: the single-block levels are gone (the pit is the whole game; Avery); loading screen (melting ice block); drift-like mounds and a "Dig here" sign; crouch; find collection and the find board |
| 2026-12-07 | Round pit rim (`PitOutline`), bigger camp deck, mound finds only in mounds |
| 2026-12-07 | Heat tools (side branch, Water Canister), rappel hooks (section 6.17), cold cases (section 6.18) |
| 2026-12-07 | Real models for penguin pair, Triceratops skull and UFO (Tripo AI) |
| 2026-12-07 | Pit round 2: 40 x 40 m, 7 layers, mounds with starter finds, Find Scanner, rescue tether, snowbird, background meshing (`PitMeshQueue`), mesh hole fix (BUGS B-007) |
| 2026-12-07 | Open pit prototype: sparse pit ice with 3 layers and tool hardness, random finds by layer, ladders, bucket lift, compactor, rumor letters, separate pit save; `IceTerrain` base class; levels mode kept behind a menu switch |
| 2026-12-07 | Real models for bone, fish and fox (Tripo AI) with hidden sphere stand-ins; `docs/CREDITS.md` |
| 2026-12-07 | Co-op over LAN: host/join/leave, late-join sync, Co-op tab, two-game smoke test |
| 2026-12-06 | First draft |
| 2026-12-06 | Round 2: climbing out of pits, tool ladder (toothpick to plasma cutter), 12 levels, pacing test, save schema 3 |
| 2026-12-06 | Visuals pass: ice shader v2, dig-site scenery, crate/shop models, lighting |
| 2026-12-06 | Content: 8 finds, progression + Dig menu + compendium, upgrade ladder, gentle chip |
| 2026-12-06 | Playtest tune-up #1: loose pieces, chip-core damage, low-condition warning, pack upgrades |
| 2026-12-06 | Milestone 1 code landed: map in section 5 filled in, `host_*` convention, ice as-built notes, test runner |
