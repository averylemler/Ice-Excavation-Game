# Workers (bears from Bearville)

Hired bear workers (Avery). Section 6.26.

| File | Job |
|---|---|
| `worker_crew.gd` | Base class of `WorkerService`: the bear list, diggers' piles, hire (first bear $500, each next one doubles), daily wage ($50 per bear per day; an unpaid bear stops until the next pay day), roles (Digger, Hauler, Conveyor operator, Idle, Artist), a hauler's drop-off (the shop or one of the hoppers, `hopper_id`), sending the list to every PC |
| `worker_service.gd` | Host: the digging tick (marks and sectors, a staircase of ladders), pay day timing, where the shop and drop-offs are. Save section `workers` |
| `worker_stairs.gd` | Pure math: the staircase of ladders diggers dig (stages that move across and turn a quarter, leaving a landing each), its ball bites, each stage's ladder, and where a digger over open air climbs down to |
| `worker_builds.gd` | Host: what bears stand through the systems that own them: ladders on a walk and in each finished stair stage (`MachineService`), support beams under deep roofs (`host_brace`, `CaveInService`) |
| `worker_diggers.gd` | Host: diggers' find jobs (child node `Diggers`): walk to the nearest find, dig around it, run to camp and wave, lead the player there (E, `request_guide`), then the next find |
| `worker_finds.gd` | Pure math: the nearest find a digger can reach, and the columns that dig it out (a staircase of ladders beside it, a ring round it and its top, leaving the ice shell), where the digger stands |
| `worker_paths.gd` | Pathfinding for walking bears, through open air only: A* between floors of neighbouring columns; a climb too tall to step is a ladder, only in an open shaft (stood when reached); standing ladders are walked; no way means no path. `set_walk_surfaces` for bridges |
| `worker_path_queue.gd` | Runs path searches a little each frame, so a bear setting out never freezes the game |
| `worker_floors.gd` | Where a bear can stand: each 0.5 m column's floors (ice, deck, boardwalk, snow, walk surfaces) with at least 1.3 m of air above, read from the ice and cached |
| `worker_route.gd` | Pure: the nodes a search found as points to walk and ladders to climb, pulled straight over easy ground |
| `worker_heap.gd` | The A* search's min-heap |
| `worker_debug.gd` | Lines for the F3 "Bear workers" panel |
| `worker_haulers.gd` | Host: hauler trips (child node `Haulers`): walk out, pick up, hand in (sell, tip into the hopper or the bucket lift), then rest at its waiting spot until the next one |
| `worker_sources.gd` | Host: what haulers may fetch, best first (digger piles, unconnected compactors, sawn blocks on the floor), where it is, and loading up |
| `worker_routes.gd` | Host: a trip's two walks, out and home, and when home is the bucket lift |
| `worker_artist.gd` | Host: the artist (child node `Artist`): carves clear ice from an Ice Polisher into sculptures, which players sell or put up in Bearville |
| `sculpture_models.gd`, `sculpture_view.gd` | The six sculptures, and showing them beside the shop and on Bearville's street. Read-only |
| `worker_haul.gd` | Pure math: timing along a path, where a hauler on its trip or rest or a bear on a walk is at any second, which ladders it has reached |
| `worker_marks.gd` | Dig marks players set by right-clicking the ice (child node `Marks`) |
| `worker_sectors.gd` | Pure math: the free pit sector nearest the camp for a digging bear |
| `worker_board.gd` | The job board on the camp deck (E: opens the bear list). Read-only |
| `worker_view.gd` | Bears at their work spot (operators facing the compactor), diggers walking, jumping and waving at camp (E on one: show me the way), haulers walking their trips (on the ground, up and down ladders facing them, carrying a block of ice in the arms or, climbing, on the back), dig mark flags. Read-only |
| `worker_outfit.gd` | The clothes: hard hat and vest colours, the artist's beret and smock |
| `worker_placer.gd` | On the local player: right-click a bear asks the level to open the bear list on that bear (`features/ui/menus/bear_roster.gd`); right-click a hopper asks it to open the rename box; right-click the pit's ice marks a dig spot (or takes one away) |
| `worker_config.gd` (+ `data/workers/worker_config.tres`, `bear_dig.tres`) | Costs, wage, day length, hiring depth; a digger's bore (an `AutomationConfig`), haul size, operator bonus |
| `worker_cheats.gd` | `bear_hire`, `bear_role <n> <role>`, `bear_payday`, `bear_mark <x> <z>`, `bear_haul_to <n> <shop|hopper number>`, `bear_dig_find <n>`, `bear_guide <n>`, `bear_route <x> <z>`, `bear_floors <x> <z>`, `depth_reach <m>` (milestones) |

- **Bears only go through open air** (Avery): never through ice or ground, and their ladders only stand in open shafts. If there is no way, a hauler skips that source for 10 s and a digger waits and looks again.
- **Digger:** digs a staircase of ladders, not a straight shaft (Avery: "whatever would be most efficient": a ladder climbs 1 m in 0.8 s, steps take twice that): stages 2.5 m tall, each 0.7 m across from the last and turning a quarter, so the floor above is left as a landing; it stands a ladder in each finished stage. When a player digs out under it (or it breaks into a tunnel) it climbs down to the floor instead of floating. With no dig mark it digs toward the nearest find (Avery): it walks there, digs a staircase beside it and around it, leaving a block of ice on the find, climbs out (standing a ladder), runs to camp and jumps and waves. Press E on it and it walks you to the find; once the find is freed it goes for the next nearest. With a dig mark it takes the oldest dig mark (right-click the ice; a digger on an automatic sector moves to a new mark at once), or else the nearest free sector, and bores it like an Ice Robot (`RobotBore`, slower and wider, same ice shell around finds). With a hauler at work its ice piles up beside it (up to 240 L); without one it carries it to the hopper or the store itself. Where its bore opens under a deep ice roof (a tunnel or cave 7 m down) it stands a support beam first.
- **Hauler:** takes ice from digger bears and from Block Compactors whose belt doesn't already run to a Trading Chute or the bear shop (Avery), and carries sawn blocks left on the floor (up to 200 L, 300 L with Hauling Sledges; Avery: blocks on the floor "can be moved by a hauler"). Never from Ice Robots, which only shoot their ice to a hopper, nor out of hoppers. It waits until a source has 15 L (a digger that stopped because its pile is full goes first), walks the path there from where it stands, climbs down (standing ladders where a step is too tall), picks up 60 L (90 L with Hauling Sledges) and brings it to the bear shop, or (digger ice) to the hopper you picked for it in the bear list ("Ice to:"; if that one is full, the ice is sold). Then it strolls to its waiting spot. Bear ladders and beams don't use up the team's.
- **Haulers and the bucket lift:** with the Bucket Lift bought, a hauler at least 2 m down that can walk to the bucket without climbing above that tips its load in there instead (the lift sells it at the top), waits for the bucket if it is away, and stays down for the next load. Haulers sent to a hopper don't use it for digger ice.
- **Conveyor operator:** stands beside the Block Compactor facing it; each (up to 2) adds 0.25 to the Block Compactor's price multiplier.
- **Artist** (Bear Artist upgrade, one per team): stands at an Ice Polisher that has clear ice, carves 200 L in 90 s, worth 2.5x that ice. Only ice from Blue Ice (12 m) and deeper turns clear.
- Hiring needs 3 igloos built in Bearville (Avery; big igloos count too, `VillageService.count_built`). Bearville only builds its third igloo once Firn ice is sold, so in practice that is a little past 3 m deep.

**Debug:** F3 "Bear workers".
