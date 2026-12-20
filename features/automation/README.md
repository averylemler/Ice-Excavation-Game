# Automation

Ice Robots, the Hopper and the conveyor line (Avery). Section 6.25.

| File | Job |
|---|---|
| `robot_service.gd` | Host: each placed robot bores straight down a bite at a time (slower in harder layers) until just above the ice's underside, never cutting the ice shell around a find. Its ice goes into its bin; with a hopper placed it launches the bin in chunks. E on a robot tips its bin into your pack. Save section `robots`, reset by a new pit |
| `hopper_service.gd` | Host: the hopper beside the pit catches launched ice (it lands after its flight time). It never sells by itself (Avery): it holds the ice until a player takes it (E, into the pack) or a hauler bear fetches it, or puts it on the conveyor line in loads when belts join it to the compactor or the bear shop. When full, robots stop launching. Save section `hopper` |
| `conveyor_belts.gd` | Base class of `ConveyorService`: belts laid on the snow outside the rim, the camp deck or the boardwalk, the Block Compactor, tracing the line |
| `conveyor_service.gd` | Host: loads ride the line; the compactor presses blocks that sell for 1.6x once a belt carries them to the bear shop, else it keeps them (E or a hauler bear takes them). A line from the hopper straight to the shop sells loose ice there. Save section `conveyor` |
| `robot_bore.gd` | Pure math: dig speed per layer, the bite's cut (`CarveOp.ROBOT_TIER`), where a robot may stand, start and bottom heights |
| `automation_line.gd` | Pure math: traces the belts from the hopper to the compactor (belts laid either way round join), which way ice rides each belt (`flow`), snapping, points along the line |
| `belt_arrows.gd` | The arrows on a belt: point and slide the way the ice rides. Green and sliding on the line from the hopper, still and orange on a loose belt (first click to second) |
| `automation_line.gd` | Pure math: traces the belts from the hopper to the compactor or the bear shop, and from the compactor to the shop (belts laid either way round join), snapping, points along the line |
| `automation_view.gd`, `automation_models.gd` | Robots (sinking with their bore, tripod and cable at the surface), flying ice chunks, hopper fill, belts with riding loads, compactor and its blocks. Placeholder shapes. Read-only, calls `request_*` |
| `automation_placer.gd` | On the local player: G robot (place / pick up), V hopper, N belt (press at the start, then the end; a green post marks the start and a see-through belt with arrows shows the way, red if the length is wrong; N on a belt picks it up), M Block Compactor |
| `automation_config.gd` (+ `data/automation/automation_config.tres`) | Every number: bore size, speed, find shell, bin, chunk size, flight time, hopper size, belt lengths and speed, block size and price |
| `automation_cheats.gd` | `give_automation`, `robot_here`, `robot_dig <n>`, `robot_speed <x>`, `hopper_here`, `hopper_take`, `belts_clear`, `line_status` |

- Upgrades (`data/upgrades/automation/`, one line in the tech tree): **Ice Robot** $3,000 -> **Hopper** $3,000 -> **Conveyor Belts + Block Compactor** $5,000 (from 7 m deep) -> **Second Ice Robot** $8,000 (from 12 m deep).
- Everything runs only while the game runs (nothing is caught up after time away), wherever the players are.
- Robots leave `find_shell` (0.3 m) of ice around every find's box, so finds are still freed by hand. The shell boxes are set on the pit (`PitTerrain.set_shell_boxes`) by `levels/pit_site_automation.gd`.
- Bear workers (`features/workers/`) reuse `RobotBore` to dig sectors and take ice from robot bins.
- Wired into the level by `levels/pit_site_automation.gd`.

**Debug:** F3 panels "Ice robots", "Hopper", "Conveyor line".
