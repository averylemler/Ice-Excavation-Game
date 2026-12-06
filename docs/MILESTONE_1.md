# Milestone 1: Playable single-player prototype

**Goal:** prove the core loop is fun. One player can chip the ice, sell it, buy one upgrade, and free an Arctic fox, using the multiplayer-ready architecture (runs as "host with no friends").

**Done when:** a new player can go from start to fox freed in 10 to 20 minutes without help, the game saves and loads mid-dig, and someone who didn't write the code can find any feature using the map in `ARCHITECTURE.md` section 5.

Tasks are in order. Each has a clear "done when" so progress is easy to check.

| # | Task | Done when | Size |
|---|---|---|---|
| 1 | **Repo and project setup.** GitHub repo, Godot 4.7.2 project, folder layout, `.gitignore`, strict typing warnings, `CLAUDE.md`, these docs committed | Empty project opens and runs; folder layout matches the doc | S |
| 2 | **Logging + debug overlay + cheat console skeleton** | `F3` and `~` work; `Log` categories toggle | S |
| 3 | **Networking skeleton.** `Net` autoload with offline backend; one example `request_/_apply_/_on_applied` path | Single-player runs through `Net`; `Net.is_host()` is true | S |
| 4 | **Ice tech spike (2 days, time-boxed).** Custom SDF + marching cubes vs Voxel Tools plugin. Measure carve feel and remesh time on a 1.5 m block | Decision written in `DECISIONS.md` | M |
| 5 | **Player controller.** Walk, look, jump, interact prompt | Can walk around a test dig site | S |
| 6 | **Ice volume + carving + mesh + collision** | Clicking ice removes an organic chip exactly where aimed; can't walk through ice; remesh < 8 ms per hit | L |
| 7 | **Starter tool (ice pick).** Raycast, cooldown, `ToolDefinition` data, hit sound and chip particles | Tool stats change by editing the `.tres` only | M |
| 8 | **Pack (inventory)** | Carving fills the pack; full pack blocks carving with a clear message | S |
| 9 | **Sell crate + wallet** | Interacting with the crate converts pack litres to money | S |
| 10 | **One upgrade** (e.g. "Sharpened pick": +40 % chip size) with shop UI | Buying it costs money and visibly makes chips bigger | M |
| 11 | **Specimen: Arctic fox (placeholder model)** with exposure %, damage and "Freed!" reward | Fox can be fully uncovered; hitting it lowers condition; bonus paid | M |
| 12 | **HUD.** Money, pack meter, exposure %, condition | All values match the debug overlay | S |
| 13 | **Save / load** with `schema_version` | Quit mid-dig, reopen, everything (including the carved ice) is the same | M |
| 14 | **Ice look pass.** First version of the ice shader (clear, blue, frosty fresh cuts, specimen visible through ice) | It looks like ice, not plastic | M |
| 15 | **Tests** for economy math, stat math, carve volume, save migration | Tests pass in CI or locally with one command | S |
| 16 | **Playtest + tuning** with 2 to 3 people | Notes recorded; prices and sizes tuned in data files | S |
| 17 | **LAN smoke test (stretch).** Two windows on one PC via ENet, both carving the same block | Both see the same ice; money only changes on host | M |

Sizes: S = up to 1 day, M = 2 to 3 days, L = about a week.

## Beyond Milestone 1, already done (2026-12-06, Avery's playtest requests)

8 finds in a fixed order, Next dig + replay, compendium, upgrade ladder to $2M, gentle chip. See DECISIONS.md "Content pass".

## Milestone 2 preview (not committed)

Steam lobbies via GodotSteam, 2 to 4 player co-op, a second tool, Tier 2 specimen, real art for the dig site.

## Progress (updated 2026-12-06)

| # | Status | Notes |
|---|---|---|
| 1 | Done | Repo, project, folders, strict typing (untyped = error) |
| 2 | Done | `Log`, F3 overlay, `~` console with per-system cheats |
| 3 | Done | `Net` with offline + ENet backends; all state changes go request -> apply -> broadcast |
| 4 | Done | Custom SDF + surface nets with threaded meshing; numbers in DECISIONS.md |
| 5 | Done | Walk, sprint, jump, look, E to interact |
| 6 | Done | Organic chips where aimed, collision, carve ~1 ms on main thread, meshing on workers |
| 7 | Done | Ice pick from `data/tools/ice_pick.tres`; crunch sound and chip particles are placeholders |
| 8 | Done | 60 L pack, full pack blocks chipping with a message |
| 9 | Done | Sell crate, $1 per litre, team wallet |
| 10 | Done | Sharpened Pick ($400, +40 % chip radius) with shop screen |
| 11 | Done | Placeholder fox, exposure %, damage on hits, freed at 90 % with bonus x condition |
| 12 | Done | HUD reads the same services as F3 |
| 13 | Done | Save on quit / 2 min / freed, carved ice included, `schema_version` + migrations |
| 14 | First pass | Clear blue refractive ice, frosty fresh cuts; needs a look on real hardware |
| 15 | Done | 32 tests incl. full-loop integration tests: `godot --headless --path . -s res://tests/run_tests.gd` |
| 16 | In progress | Avery playtest #1: fox freed, ~$2,400 earned (felt right). Fixes: loose pieces, lag, chip-core damage, 10 % warning, 3 pack upgrades |
| 17 | Not started | ENet backend exists; no join UI or two-window test yet |
