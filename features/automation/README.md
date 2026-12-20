# Automation

Ice Robots, the Hopper and the conveyor line (Avery). Section 6.25.

| File | Job |
|---|---|
| `robot_service.gd` | Host: each placed robot bores straight down a bite at a time (slower in harder layers) until just above the ice's underside, never cutting the ice shell around a find. Its ice goes into its bin; with a hopper placed it launches the bin in chunks. E on a robot tips its bin into your pack. Save section `robots`, reset by a new pit |
| `hopper_service.gd` | Host: the hopper beside the pit catches launched ice (it lands after its flight time). STORE mode sells it every few seconds; LINE mode puts it on the conveyor line in loads. When full, robots stop launching. Save section `hopper` |
| `conveyor_service.gd` | Host: belts laid anywhere on the snow outside the rim, and the Block Compactor. Belts that join from the hopper to the compactor make the line; loads ride it and the compactor presses blocks that sell for 1.6x. Save section `conveyor` |
| `robot_bore.gd` | Pure math: dig speed per layer, the bite's cut (`CarveOp.ROBOT_TIER`), where a robot may stand, start and bottom heights |
| `automation_line.gd` | Pure math: traces the belts from the hopper to the compactor (belts laid either way round join), which way ice rides each belt (`flow`), snapping, points along the line |
| `belt_arrows.gd` | The arrows on a belt: point and slide the way the ice rides. Green and sliding on the line from the hopper, still and orange on a loose belt (first click to second) |
| `automation_view.gd`, `automation_models.gd` | Robots (sinking with their bore, tripod and cable at the surface), flying ice chunks, hopper fill, belts with riding loads, compactor and its blocks. Placeholder shapes. Read-only, calls `request_*` |
| `automation_placer.gd` | On the local player: G robot (place / pick up), V hopper, N belt (press at the start, then the end; a green post marks the start and a see-through belt with arrows shows the way, red if the length is wrong; N on a belt picks it up), M Block Compactor |
| `automation_config.gd` (+ `data/automation/automation_config.tres`) | Every number: bore size, speed, find shell, bin, chunk size, flight time, hopper size, belt lengths and speed, block size and price |
| `automation_cheats.gd` | `give_automation`, `robot_here`, `robot_dig <n>`, `robot_speed <x>`, `hopper_here`, `hopper_mode`, `belts_clear`, `line_status` |

- Upgrades (`data/upgrades/automation/`, one line in the tech tree): **Ice Robot** $3,000 -> **Hopper** $3,000 -> **Conveyor Belts + Block Compactor** $5,000 (from 7 m deep) -> **Second Ice Robot** $8,000 (from 12 m deep).
- Everything runs only while the game runs (nothing is caught up after time away), wherever the players are.
- Robots leave `find_shell` (0.3 m) of ice around every find's box, so finds are still freed by hand. The shell boxes are set on the pit (`PitTerrain.set_shell_boxes`) by `levels/pit_site_automation.gd`.
- Bear workers (`features/workers/`) reuse `RobotBore` to dig sectors and take ice from robot bins.
- Wired into the level by `levels/pit_site_automation.gd`.

**Debug:** F3 panels "Ice robots", "Hopper", "Conveyor line".
