# Automation

Ice Robots, Hoppers, Block Compactors, Trading Chutes and the conveyor lines between them (Avery). Section 6.25. Every machine and belt is built from a paid blueprint (`features/blueprints/`).

| File | Job |
|---|---|
| `robot_service.gd` | Host: each placed robot bores straight down a bite at a time (slower in harder layers) until just above the ice's underside, never cutting the ice shell around a find. Its ice goes into its bin; it launches the bin in chunks to the nearest hopper with room. E on a robot tips its bin into your pack. Save section `robots`, reset by a new pit |
| `hopper_service.gd` | Host: the hoppers beside the pit (a list) catch launched ice (it lands after its flight time). A hopper never sells by itself (Avery): it holds the ice until a player takes it (E, into the pack), or puts it on its own conveyor line in loads. When every hopper is full, robots stop launching. Save section `hopper` |
| `hopper_list.gd` | Base class of `HopperService`: the built hoppers, building one, where it may stand, sending the list to every PC |
| `hopper_names.gd` | What each hopper is called (child node `Names`): "Hopper N" in build order until a player renames it (`request_rename`; an empty name gives the number back) |
| `conveyor_belts.gd` | Base class of `ConveyorService`: the built belts, compactors and chutes, and `retrace()`, which traces every line (each hopper to a compactor, chute or the bear shop; each compactor's blocks to a chute or the shop) |
| `conveyor_service.gd` | Host: loads ride each line; a compactor presses blocks worth 1.5x (plus `block_price` upgrades) and sends them down its own line or keeps them (E or a hauler bear takes them); chutes and the shop buy what arrives. Save section `conveyor` |
| `line_machine_list.gd` | Base class of `LineMachineService`: the built Belt Splitters, Storage Silos, Sorters and Ice Polishers, building one, a sorter's routes (`request_route`) |
| `line_machine_service.gd` | Host: what each of them takes in and sends on: the splitter shares, the sorter sorts by pit layer, the silo stores, the polisher turns blocks into polished or clear ice. Save section `line_machines` |
| `line_machine_view.gd`, `line_machine_models.gd` | Their looks: silo gauge, polishing wheel, signs, belt numbers on sorters. Read-only |
| `line_machine_cheats.gd` | `give_line_machines`, `machine_here <kind>`, `machine_ice <id> <litres> <layer> [block]`, `sculpture_give` |
| `ice_load.gd`, `ice_store.gd` | A batch of ice (form, pit layer, litres, value) and a store that keeps batches apart by form and layer |
| `block_press.gd` | What each compactor is filling and has in stock, by layer |
| `automation_saves.gd` | Reads older one-hopper, one-compactor save sections as the newer lists |
| `automation_kinds.gd` | The blueprint kinds (Ice Robot, Hopper, Block Compactor, Trading Chute, the line machines, belt): prices, ice, where they may go, what they build |
| `robot_bore.gd` | Pure math: dig speed per layer, the bite's cut (`CarveOp.ROBOT_TIER`), where a robot may stand, start and bottom heights |
| `automation_line.gd` | Pure math: traces belts from a machine to the machine that takes the ice (belts laid either way round join), the whole network (`trace_network`), which way ice rides each belt (`flow_all`: only connected lines turn a belt round, B-043), snapping, splitting long runs, machine ports |
| `automation_work.gd` | The night rule: machines ask `AutomationWork.works(spot)`; the lighting system sets the rule |
| `belt_arrows.gd` | The arrows on a belt: point and slide the way the ice rides. Green and sliding on a connected line, still and orange on a loose belt |
| `automation_view.gd`, `automation_models.gd` | Robots (sinking with their bore, tripod and cable at the surface, aiming at the nearest hopper) and flying ice chunks; every model (the Trading Chute is the green bin with a gold coin). Shapes: `robot_models.gd`, `yard_models.gd`, `belt_models.gd`, shared hatches, stripes and gauges `machine_parts.gd`, built with `MeshForge` (`core/look/`) |
| `yard_view.gd` | Hoppers (filling up, with a gauge), compactors (the plate stamps each block), chutes, built belts with arrows, loads riding, "+$" pops. Each machine's body has meta `machine` = `h:<id>`, `c:<id>` or `t:<id>`. Read-only, calls `request_*` |
| `automation_placer.gd`, `automation_preview.gd` | On the local player: `BlueprintPlacer` (places everything) plus the quick keys, G on a robot (pick up) and belts: click the machine it starts at (or the ground), click the ground for bends, click the machine it ends at (or E). X on a belt takes it down. No N key |
| `automation_config.gd` (+ `data/automation/automation_config.tres`) | Every number: bore size, speed, find shell, bin, chunk size, flight time, hopper size, belt lengths and speed, block size and price, blueprint prices and ice |
| `automation_cheats.gd` | `give_automation`, `robot_here`, `robot_dig <n>`, `robot_speed <x>`, `hopper_here`, `hopper_rename <n> <name>`, `compactor_here`, `chute_here`, `hopper_take`, `belts_clear`, `line_status` |

- Upgrades (`data/upgrades/automation/`): **Ice Robot** $3,000 -> **Hopper** $3,000 -> **Conveyor Belts + Block Compactor** $5,000 (from 7 m deep) -> **Trading Chute** $8,000; **Second Ice Robot** $8,000 (from 12 m deep). **Belt Splitter** $6,000 and **Storage Silo** $10,000 (7 m); **Sorter** $20,000 and **Ice Polisher** $30,000 (12 m); **Bear Artist** $150,000 (33 m). Block price: **Hydraulic Press** +0.2, **Block Polisher** +0.3, **Block Engraver** +0.4.
- Blueprint prices: first machine of a kind $500, each next one $1,000 more (built and blueprints count); belts $50 per metre. Plus ice from your pack.
- Everything runs only while the game runs (nothing is caught up after time away), wherever the players are.
- Robots leave `find_shell` (0.3 m) of ice around every find's box, so finds are still freed by hand. The shell boxes are set on the pit (`PitTerrain.set_shell_boxes`) by `levels/pit_site_automation.gd`.
- Bear workers (`features/workers/`) reuse `RobotBore` to dig sectors and take ice from robot bins, hoppers and compactors.
- Wired into the level by `levels/pit_site_automation.gd`.

**Debug:** F3 panels "Ice robots", "Hopper", "Conveyor line" (every line and compactor), "Line machines", "Blueprints".
