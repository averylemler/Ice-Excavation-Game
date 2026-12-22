# Upgrade looks

Visible upgrades (Avery 2026-12-20: "it would be motivating and exciting to see things change visually ... throughout all upgrades"). Section 6.33 of `docs/ARCHITECTURE.md`.

| File | Job |
|---|---|
| `upgrade_looks.gd` | Shows each look's prop at its anchor while the team owns its upgrade. Listens to `UpgradeService.stats_changed` (fires on buy, save load and join), so upgrades bought before looks existed show up too. Read-only |
| `upgrade_look.gd`, `upgrade_looks_config.gd` (+ `data/upgrade_looks/upgrade_looks.tres`) | One look = upgrade, anchor, PropKit prop, offset, turn, scale. Adding a look is one entry |

Anchors (registered by `levels/pit_site_looks.gd`): `museum` (`Museum.front_anchor`, door at the origin, hall toward -z), `museum_giant` (`Museum.giant_anchor`), `bearville` (`VillageView.looks_anchor`, the square's middle, +z toward camp), `bear_stand` (the stand, front +z), `camp` (the tent props).

Looks that are part of one system's own models live in that system: glass cases over every museum stand (`Museum._apply_glass`, `MuseumExhibit.set_glass`, upgrade `MuseumConfig.glass_upgrade`) and robot floodlights (`features/automation/robot_lamps.gd`). Props are built in `core/prop_kit.gd`, `prop_kit_town.gd`, `prop_kit_museum.gd`.

**Debug:** F3 "Upgrade looks" (what is showing where); cheat `unlock_all_upgrades`. Screenshots before / after / at night: `tools/upgrade_look_shots.gd`.

Bearville's lampposts and recruiting posters are not in the list: `features/village/village_decor.gd` puts them up. It keeps clear of the props here through `UpgradeLooks.footprints()` (each look's `radius`).
