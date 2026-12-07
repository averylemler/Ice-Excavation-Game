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
│  ├─ upgrades/               ← one UpgradeDefinition per upgrade
│  ├─ specimens/              ← one SpecimenDefinition per specimen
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
│  ├─ save/
│  ├─ ui/
│  └─ debug/
├─ levels/                    ← level scenes that assemble features (dig_site.tscn)
├─ assets/                    ← models, textures, audio (no scripts); finds in assets/specimens/<find>/
└─ tests/                     ← automated tests, mirrors features/ layout
```

### 4.1 Autoloads (global singletons)

| Name | File | Responsibility |
|---|---|---|
| `Log` | `autoload/log.gd` | Categorised logging (`Log.info("ice", "...")`). Can turn categories on/off |
| `Net` | `features/networking/net.gd` | Who is host, peer list, start/join/leave session. Wraps Steam or ENet or offline. Owns `Net.steam` (a `SteamLobby` child node, not a separate autoload) |
| `GameSession` | `autoload/game_session.gd` | Holds references to the live services for the current dig (ice, specimen, inventory, economy, upgrades, progression). Set when the level loads, cleared when it unloads |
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
| Level order, unlocks, Next dig, replay | `features/progression/progression_service.gd`, `data/progression.tres` (12 levels, saved by find id) | done |
| Economy pacing check (2 to 3 upgrades per level) | `tests/economy/test_pacing.gd` | done |
| Compendium records (best condition, times freed) | `features/progression/progression_service.gd` | done |
| Dig menu (Tab): this dig, levels, compendium | `features/ui/menus/dig_menu.gd` | done |
| Money text ("$1,234") | `core/format.gd` | done |
| Session start / join / host, player messages | `features/networking/net.gd` | done |
| Co-op: host / join / leave (LAN and Steam), sending the whole dig to a joining player | `features/coop/coop_service.gd` (node `Services/CoopService` in the level), cheats in `coop_cheats.gd` | done |
| Co-op tab in the Dig menu | `features/ui/menus/coop_tab.gd` | done |
| Which tool a friend is holding (synced) | `PlayerController.held_tool`, synced by `Sync` in `features/player/player.tscn` | done |
| Two-game co-op smoke test | `tools/lan_test.sh`, `tools/lan_test.gd`, `lan_test_steps.gd`; one-game tests in `tests/coop/` | done |
| Offline vs ENet vs Steam backend | `features/networking/backends/*.gd` (`steam_backend.gd` makes GodotSteam's `SteamMultiplayerPeer`) | done |
| Steam: start Steam, make/join lobbies, invite window, friends who are playing, `+connect_lobby` invites | `features/networking/steam/steam_lobby.gd` (`Net.steam`) | done, tested with a fake Steam; real Steam needs Avery's test |
| Steam App ID and lobby settings (480 = Valve's test app until we have our own) | `data/steam_config.tres` (`features/networking/steam/steam_config.gd`) | done |
| Fake Steam for tests | `tests/networking/fake_steam.gd`, `fake_steam_peer.gd`; tests in `tests/coop/test_coop_steam.gd` | done |
| Level assembly, wiring, rebuilding for a new find | `levels/dig_site.gd` (`_build_level`), `levels/dig_site.tscn` | done |
| Player movement and camera | `features/player/player_controller.gd`, `data/player_config.tres` | done |
| Walking up steps, climbing out of pits (hold Space at a ledge) | `features/player/ledge_climber.gd`, used by `player_controller.gd`; heights in `data/player_config.tres`. Tested on a staircase dug into the mammoth block (`tests/player/test_climbing.gd`) | done |
| Get unstuck (Dig menu button, `unstuck` cheat) | `levels/dig_site.gd` `unstick_player()`, button in `features/ui/menus/dig_menu.gd` | done |
| Player input actions (keys) | `project.godot` Input Map, names in `core/input_actions.gd` | done |
| Physics layers | `project.godot` layer names, `core/physics_layers.gd` | done |
| "Press E" objects | `core/interactable.gd`, `features/player/interactor.gd` | done |
| Player spawn / despawn | `features/player/player_spawner.gd` | done |
| Aiming and swinging a tool, switching tools (wheel, Q, 1-9) | `features/tools/tool_user.gd` | done |
| Tool ladder (toothpick -> plasma cutter): which tools the team owns | `data/tools/*.tres` (`tier`, `starts_owned`), shop upgrades `data/upgrades/tool_*.tres` (`unlocks_tool`), `UpgradeService.owns_tool()` / `get_owned_tools()` | done |
| Host refuses unowned tools, smallest chip size on coarse blocks | `features/ice/ice_service.gd` (`_apply_carve`), `min_chip_radius_cells` in `data/ice_config.tres` | done |
| Tool bar at the bottom of the screen | `features/ui/hud/tool_bar.gd` (made by `hud.gd`) | done |
| First-person tool models + swing animation | models built from shapes in `features/tools/tool_models.gd`, shown and animated by `tool_view.gd` | done (placeholder) |
| Tool stats (size, speed, ...) | `data/tools/*.tres`, class `features/tools/tool_definition.gd` | done |
| Loading every .tres in a data folder | `core/resource_catalog.gd` | done |
| Ice data (the volume grid), litres removed | `features/ice/ice_volume.gd` | done |
| Loose ice pieces auto-collected | `features/ice/ice_volume.gd` (`remove_loose_pieces`), limits in `data/ice_config.tres` | done |
| Carve shape (organic chip) | `features/ice/carve_brush.gd`, `carve_op.gd` | done |
| Turning ice data into a mesh | `features/ice/ice_mesher.gd` | done |
| Ice chunk node (mesh + collision) | `features/ice/ice_chunk.gd` | done |
| Coarse ice collision players walk on (layer `ice_walk`) vs detailed collision tools aim at (layer `ice`) | `IceMesher.build_walk_faces()`, `ice_chunk.gd`, player mask in `player_controller.gd`, layers in `core/physics_layers.gd` | done |
| Specimen collision (primitive shapes per part, from `ShapeParts` on real models) | `features/specimen/specimen.gd` `_simple_shape()` | done |
| Speed tests (walking against dug ice, chipping next to a find) | `tests/perf/test_dig_performance.gd` | done |
| Ice block node, threaded chunk rebuilds | `features/ice/ice_block.gd`, `data/ice_config.tres` | done |
| Carve validation, authority, RPC | `features/ice/ice_service.gd` | done |
| Flying ice debris + hit sound (cosmetic) | `features/ice/ice_debris.gd` | done (placeholder sound) |
| Ice material / shader (absorption tint, bubbles, cracks, frost on cuts) | `features/ice/ice.gdshader`, tunables in `ice_material.tres` | done (second pass) |
| Dig-site scenery (mountains, camp, heater, flags, drifts, falling snow) | `levels/props/dig_site_props.tscn` | done (placeholder art) |
| Sell crate and tool shop looks + signs | `levels/props/sell_crate_model.tscn`, `shop_table_model.tscn` | done (placeholder art) |
| Sky, sun, fog, snow ground | `levels/dig_site.tscn` (Environment, Sun, Ground) | done |
| Specimen shape (distance function; real models use only the hidden `ShapeParts` node) | `features/specimen/specimen_shape.gd` (`shape_meshes`) | done |
| Specimen exposure % and damage (chip core only) | `features/specimen/specimen.gd` (`penetration`), `specimen_service.gd` | done |
| Low-condition warning | `features/specimen/specimen_service.gd` (`condition_low`), HUD colour in `features/ui/hud/hud.gd` | done |
| Specimen data (bonus, block size, cell size, ice price, compendium text) | `data/specimens/*.tres` | done |
| Find surface detail (bumpy, mottled look on placeholder parts) | `features/specimen/look/specimen_surface.gd`, numbers in `data/specimen_look.tres` | done |
| Asset purchase plan (what to buy first, cost, how it plugs in) | `docs/ASSET_PLAN.md` | done |
| Placeholder models (9 finds) | `features/specimen/placeholder/*.tscn` | done (placeholder) |
| Real models: bone, fish, fox (Tripo AI, .glb + hidden sphere stand-ins for gameplay) | scenes `features/specimen/models/*.tscn`, meshes/textures `assets/specimens/<find>/`, licences `docs/CREDITS.md`, tests `tests/specimen/test_real_models.gd` | done |
| Hollowing the specimen out of the ice | `features/specimen/specimen.gd` (`cavity_parts`), `features/ice/ice_service.gd` (`build_block`) | done |
| Pack (carried ice) | `features/inventory/inventory_service.gd`, `data/inventory_config.tres` | done |
| Selling ice, wallet | `features/economy/economy_service.gd`, `wallet_state.gd`, `sell_station.gd` | done |
| Prices | `data/economy.tres` (base), `ice_price_multiplier` per find, `sell_price` upgrades; combined in `EconomyService.get_price_per_litre` | done |
| Upgrade purchase and effects | `features/upgrades/upgrade_service.gd`, `data/upgrades/*.tres` | done |
| Player stats with upgrades applied | `features/upgrades/stat_block.gd`, `stat_ids.gd` | done |
| HUD (money, pack, progress) | `features/ui/hud/hud.gd` | done |
| Shop screen ("Shop" tab: next step of each line) | `features/ui/shop/shop_panel.gd` | done |
| Shop tech tree tab (every upgrade line, owned / next / locked / coming later) | `features/ui/shop/tech_tree_view.gd`; future tools are `data/tools/*.tres` with `coming_later = true` (`ToolCatalog.get_coming_later()`) | done |
| Save / load | `features/save/save_service.gd`, `save_migrations.gd` | done |
| Debug overlay and cheat console | `features/debug/*`, cheats in each feature's `*_cheats.gd` | done |
| Automated tests | `tests/run_tests.gd`, `tests/test_case.gd`, `tests/<system>/test_*.gd` | done |
| Dev tools (ice benchmark, litres per swing per tool size, long-dig soak test, screenshots, gallery of all finds) | `tools/bench_ice.gd`, `tools/bench_tools.gd`, `tools/soak_ice.gd`, `tools/screenshot.gd` | done |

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

**Files:** `ice_volume.gd` (grid data, apply CarveOp, litres removed), `ice_block.gd` (the node that owns the volume and chunks, threaded rebuilds), `ice_config.gd`, `carve_brush.gd` (brush shape math), `ice_mesher.gd` (grid -> mesh, pure function), `ice_chunk.gd/.tscn` (MeshInstance3D + StaticBody3D), `ice_service.gd` (authority, validation, RPC), `ice_debris.gd` (cosmetic flying chips, not networked), `ice.gdshader`.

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

**Files:** `tool_definition.gd` (Resource: id, display name, tier, starts_owned, model, brush radius, roughness, swing cooldown, reach, specimen impact, model, sounds), `tool_user.gd` (component on the player), `tool_view.gd` (first-person model + animation), `tool_models.gd` (placeholder models), `data/tools/*.tres`. Prices live on the matching shop upgrade (`data/upgrades/tool_*.tres`).

**Signals:** `ToolUser.swung(tool: ToolDefinition, hit: bool)`, `ToolUser.equipped(tool: ToolDefinition)`.

**Debug:** overlay shows current tool, effective stats after upgrades, and the last raycast hit point. Cheats `give_tool <id>` (own it and hold it), `unlock_tools`.

### 6.4 Inventory (the pack)

**Responsibility:** how much ice each player is carrying, and pack capacity. Host-owned; each client sees its own pack.

**Files:** `inventory_service.gd`, `pack_state.gd`.

**Signals:** `pack_changed(peer_id: int, litres: float, capacity: float)`, `pack_full(peer_id: int)`.

**Debug:** overlay shows pack for each peer; cheat `fill_pack`.

### 6.5 Economy

**Responsibility:** the wallet, selling ice, and paying for things. The **only** place money changes.

**Files:** `economy_service.gd` (`request_sell`, `request_spend`, `_apply_*`), `wallet_state.gd`, `sell_station.gd/.tscn` (the crate you interact with; it only calls `request_sell`), `data/economy.tres` (`EconomyConfig`: price per litre, specimen bonus multiplier).

**Signals:** `money_changed(new_total: int, delta: int, reason: StringName)`.

Money is stored as an **integer** (whole dollars) to avoid rounding bugs. Every change records a `reason` (`&"sell"`, `&"buy_upgrade"`, `&"specimen_bonus"`, `&"cheat"`), and the last 50 transactions are kept in memory and shown on the debug overlay.

**Debug:** cheat `add_money 1000`; transaction log in overlay; unit tests for sell math.

### 6.6 Upgrades

**Responsibility:** what can be bought, what's owned, and computing final stats (base tool stats + upgrade modifiers).

**Files:** `upgrade_definition.gd` (Resource: id, cost, requirement, list of stat modifiers), `upgrade_service.gd` (`request_buy`, which asks EconomyService to spend first), `stat_block.gd` (pure function: base stats + modifiers -> final stats), `data/upgrades/*.tres`.

**Signals:** `upgrade_purchased(upgrade_id: StringName)`, `stats_changed()`, `tools_changed()`.

**Debug:** overlay lists owned upgrades and final stats; cheat `unlock_upgrade <id>`; `stat_block.gd` is fully unit-tested since it is pure math.

### 6.7 Player

**Responsibility:** first-person movement, camera, interaction prompt ("Press E to sell"), and holding a `ToolUser`. Input only runs on the PC that owns this player.

**Files:** `player.tscn`, `player_controller.gd` (CharacterBody3D movement), `player_camera.gd`, `interactor.gd` (raycast for interactables), `player_spawner.gd` (spawns one player per peer using `MultiplayerSpawner`).

**Networking:** each player's position, look direction and held tool are synced with a `MultiplayerSynchronizer`; the owning peer is authority over its own movement (normal for co-op), but **not** over money, ice or inventory.

**Joining (late-join sync):** a joining PC removes its own offline player, connects, then asks the host for the whole dig. The host sends the same sections a save file has (`SaveService.build_save_data()`), and the client loads them with `SaveService.apply_sections()`. The client's own save is never written while it is a client. Leaving reloads the level, which loads its own save again. Code: `features/coop/coop_service.gd`.

**Debug:** overlay shows position, velocity, on-floor, climbing, authority peer id. Cheats `noclip`, `unstuck`.

**Climbing:** `LedgeClimber` (pure helper, uses `test_move` only) finds a ledge in front of the player. Steps up to `step_height` are walked up; ledges up to `mantle_height` are climbed while jump is held, so a player can always get out of a pit they dug (BUGS B-005).

### 6.8 Networking

**Responsibility:** start a session (offline, host, join), track peers, and expose `Net.is_host()`. Hides *which* backend is in use.

**Backends:** `offline_backend.gd` (Godot's `OfflineMultiplayerPeer`, used for single-player and Milestone 1), `enet_backend.gd` (LAN/localhost testing), `steam_backend.gd` (GodotSteam + SteamMultiplayerPeer; the "address" is the host's Steam ID).

**Steam lobbies:** `steam/steam_lobby.gd`, a child of `Net` reached as `Net.steam`. It talks to the GodotSteam plugin by name (`Engine.get_singleton("Steam")`), so the project runs without the plugin and Steam simply shows as unavailable. Flow: `CoopService.request_host_steam()` → `Net.steam.request_create_lobby()` → `lobby_hosted` → `CoopService` calls `Net.start_host(Net.steam.make_backend())`. Joining: invite / friends list / `request_join_steam(lobby)` → `lobby_entered(owner)` → `Net.join(steam backend, owner Steam ID)`. `SteamLobby` never starts sessions itself. Settings (App ID) in `data/steam_config.tres`. Debug: F3 "Steam" panel; cheats `steam_host`, `steam_join <lobby>`, `steam_friends`.

**Rules:** only services send RPCs, and every RPC has a comment saying who may call it. Late joiners receive a full snapshot: each service implements `get_snapshot() -> Dictionary` and `load_snapshot(data)`, which are the same functions save/load uses.

**Signals:** `Net.peer_joined(id)`, `Net.peer_left(id)`, `Net.session_started()`, `Net.session_ended(reason)`.

**Debug:** overlay shows backend, peer list, ping. Log category `net` logs every RPC in dev builds. Run two game windows on one PC with the ENet backend (Godot's "Debug > Run multiple instances").

### 6.9 UI

**Responsibility:** HUD (money, pack meter, specimen exposure %, condition), shop, pause menu, interaction prompts. **Read-only**: listens to service signals; calls `request_*` to act.

**Files:** `features/ui/hud/`, `features/ui/shop/`, `features/ui/menus/`. One scene + one script per screen.

**Debug:** if a number on screen is wrong, compare with the debug overlay (which reads the service directly). If the overlay is right, the bug is in UI; if wrong, it's in the service.

### 6.10 Save data

**Responsibility:** save and load progress. Host only.

**Format:** one file per save slot in `user://saves/slot_<n>.save`, containing a header (`schema_version`, game version, date) and one section per service from `get_snapshot()`. The ice volume is stored compressed. Saves happen on quit, on specimen freed, and every 2 minutes.

**Versioning:** every save has `schema_version`. `save_migrations.gd` has one function per version bump (`_migrate_1_to_2`), so old saves never break silently.

**Debug:** cheat `save_dump` prints the current save as readable text; a corrupt save is renamed to `.bad` and logged rather than crashing.

### 6.11 Debug tools

`features/debug/`: an overlay toggled with `F3` (one panel per system, each panel owned by that system) and a cheat console on the `~` key. Both are stripped from release builds. **Every new system should add a panel and the cheats it needs to reproduce bugs.**

---

## 7. Coding conventions

- **Style:** follow the official GDScript style guide: `snake_case` files, functions and variables; `PascalCase` classes and nodes; `CONSTANT_CASE` constants.
- **Typing:** static types on everything. Project settings will set "Untyped Declaration" and "Unsafe *" warnings to **Error**.
- **Script layout order:** `class_name`, `extends`, `##` doc comment, signals, enums, constants, `@export`s, public vars, private vars (`_name`), `@onready`, built-in callbacks (`_ready`, `_process`), public methods, private methods.
- **Signals** are named in past tense (`money_changed`, `specimen_freed`). Connect them in code in `_ready()`, not in the editor, so connections are searchable.
- **Node paths:** use `%UniqueName` or `@export` references. Never `get_node("../../..")`.
- **No magic numbers:** constants or Resource fields.
- **Errors:** use `assert()` for programmer mistakes and `push_error()` + `Log.error()` for runtime problems. Never silently ignore a failure.
- **IDs:** use `StringName` ids (`&"ice_pick"`) defined in the Resource, never display names.
- **Tests:** pure logic (economy math, stat math, carve volume math, save migrations) must have tests in `tests/`. Framework: a small built-in runner (`tests/run_tests.gd`, no plugin). Run: `godot --headless --path . -s res://tests/run_tests.gd` (add `-- economy` to run only matching files). Integration tests in `tests/integration/` play the loop through the real level.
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
| 2026-12-07 | Steam lobbies: host on Steam, invite friends, join friends (test App ID 480) |
| 2026-12-07 | Real models for bone, fish and fox (Tripo AI) with hidden sphere stand-ins; `docs/CREDITS.md` |
| 2026-12-06 | First draft |
| 2026-12-07 | Co-op over LAN: host/join/leave, late-join sync, Co-op tab, two-game smoke test |
| 2026-12-06 | Round 2: climbing out of pits, tool ladder (toothpick to plasma cutter), 12 levels, pacing test, save schema 3 |
| 2026-12-06 | Visuals pass: ice shader v2, dig-site scenery, crate/shop models, lighting |
| 2026-12-06 | Content: 8 finds, progression + Dig menu + compendium, upgrade ladder, gentle chip |
| 2026-12-06 | Playtest tune-up #1: loose pieces, chip-core damage, low-condition warning, pack upgrades |
| 2026-12-06 | Milestone 1 code landed: map in section 5 filled in, `host_*` convention, ice as-built notes, test runner |
