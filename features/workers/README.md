# Workers (bears from Bearville)

Hired bear workers (Avery). Section 6.26.

| File | Job |
|---|---|
| `worker_crew.gd` | Base class of `WorkerService`: the bear list, hire (first bear $500, each next one doubles), daily wage ($50 per bear per day; an unpaid bear stops until the next pay day), roles (Digger, Hauler, Conveyor operator, Idle; Artist coming later), a hauler's drop-off (shop or hopper), sending the list to every PC |
| `worker_service.gd` | Host: the digging tick, diggers' piles, support beams under deep roofs, pay day timing. Save section `workers` |
| `worker_haulers.gd` | Host: hauler trips (child node `Haulers`): pick the bore with the most ice, stand a ladder, pick up, sell or tip into the hopper |
| `worker_haul.gd` | Pure math: a trip's timeline and where the bear is at any second, the ladder spot on a bore's wall |
| `worker_path.gd` | Pathfinding (Avery): A* over a grid of the ice's top (or the deck), big steps up or down cost extra, so walking bears go around bores, holes, mounds and dug cliffs; corners pulled straight. The host finds a hauler's route once per trip; it travels in the trip |
| `worker_marks.gd` | Dig marks players set by right-clicking the ice (child node `Marks`) |
| `worker_sectors.gd` | Pure math: the free pit sector nearest the camp for a digging bear |
| `worker_view.gd` | Bears at their work spot, haulers walking their trips (on the ground, up and down ladders, carrying a block of ice), dig mark flags, outfits (placeholder hat and vest), the job board on the camp deck (E: opens the bear list, where you hire). Read-only |
| `worker_placer.gd` | On the local player: right-click a bear asks the level to open the bear list on that bear (`features/ui/menus/bear_roster.gd`); right-click the pit's ice marks a dig spot (or takes one away) |
| `worker_config.gd` (+ `data/workers/worker_config.tres`, `bear_dig.tres`) | Costs, wage, day length, hiring depth; a digger's bore (an `AutomationConfig`), haul size, operator bonus, pathfinding (grid size, biggest easy step, climb cost) |
| `worker_cheats.gd` | `bear_hire`, `bear_role <n> <role>`, `bear_payday`, `bear_mark <x> <z>`, `bear_haul_to <n> <shop|hopper>`, `bear_route <x> <z>` (the route a hauler would walk there), `depth_reach <m>` (milestones) |

- **Digger:** takes the oldest dig mark (right-click the ice; a digger on an automatic sector moves to a new mark at once), or else the nearest free sector, and bores it like an Ice Robot (`RobotBore`, slower and wider, same ice shell around finds). With a hauler at work its ice piles up beside it (up to 240 L); without one it carries it to the hopper or the store itself. Where its bore opens under a deep ice roof (a tunnel or cave 7 m down) it stands a support beam first.
- **Hauler:** waits at its drop-off until a digger or robot has 15 L, walks there on a route around holes and cliffs, climbs down (standing a ladder if the bore is deeper than 1.5 m), picks up 60 L and brings it to the bear shop, or to the hopper if you switched it in the bear list. Bear ladders and beams don't use up the team's.
- **Conveyor operator:** each (up to 2) adds 0.25 to the Block Compactor's price multiplier.
- Hiring needs 3 igloos built in Bearville (Avery; big igloos count too, `VillageService.count_built`). Bearville only builds its third igloo once Firn ice is sold, so in practice that is a little past 3 m deep.

**Debug:** F3 "Bear workers" (each hauler's route: corners and length).
