# Workers (bears from Bearville)

Hired bear workers (Avery). Section 6.26.

| File | Job |
|---|---|
| `worker_service.gd` | Host: hire (first bear $500, each next one doubles), daily wage ($50 per bear per 20 min of play; an unpaid bear stops until the next pay day), roles (Digger, Hauler, Conveyor operator, Idle; Artist coming later), the digging and hauling ticks. Save section `workers` |
| `worker_sectors.gd` | Pure math: the free pit sector nearest the camp for a digging bear |
| `worker_view.gd` | Bears standing at their work spot (no walking, keeps many bears cheap), outfits (placeholder hat and vest), the job board on the camp deck (E: opens the bear list, where you hire). Read-only |
| `worker_placer.gd` | On the local player: right-click a bear asks the level to open the bear list on that bear (`features/ui/menus/bear_roster.gd`) |
| `worker_config.gd` (+ `data/workers/worker_config.tres`, `bear_dig.tres`) | Costs, wage, day length, hiring depth; a digger's bore (an `AutomationConfig`), haul size, operator bonus |
| `worker_cheats.gd` | `bear_hire`, `bear_role <n> <role>`, `bear_payday`, `depth_reach <m>` (milestones) |

- **Digger:** takes the nearest free sector and bores it like an Ice Robot (`RobotBore`, slower and wider, same ice shell around finds). Its ice goes to the hopper, or straight to the store without one.
- **Hauler:** every 6 s carries 40 L out of the fullest robot bin to the hopper or store, so robots without a hopper keep digging.
- **Conveyor operator:** each (up to 2) adds 0.25 to the Block Compactor's price multiplier.
- Hiring needs 3 igloos built in Bearville (Avery; big igloos count too, `VillageService.count_built`). Bearville only builds its third igloo once Firn ice is sold, so in practice that is a little past 3 m deep.

**Debug:** F3 "Bear workers".
