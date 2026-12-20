class_name WorkerConfig
extends Resource
## Tunable numbers for hired bear workers from Bearville (Avery). Edit
## data/workers/worker_config.tres. Must NOT contain logic.

## The first bear costs this; each one after costs cost_growth times the last (Avery: doubling).
@export var hire_cost: int = 500
@export var cost_growth: float = 2.0
@export var max_bears: int = 8
## Each bear's wage, paid every day of play (Avery: $50 a day), at sunrise
## of the day and night cycle (data/daynight/day_night_config.tres: 12 min
## day + 12 min night). day_seconds is only used where there is no clock.
@export var daily_fee: int = 50
@export var day_seconds: float = 1200.0
## Hiring needs this many igloos built in Bearville first (Avery: 3 igloos,
## VillageService). Big igloos count too.
@export var igloos_needed: int = 3
@export var igloo_kinds: Array[StringName] = [&"igloo", &"big_igloo"]

@export_group("Digger")
## How a digging bear bores its sector: same numbers as an Ice Robot
## (a second AutomationConfig, data/workers/bear_dig.tres), but slower and wider.
@export var dig: AutomationConfig
## Sectors bears pick from are this far apart (m), nearest the camp first.
@export var sector_step: float = 3.0
## With a hauler at work, a digger piles its ice beside it for the haulers
## to carry and waits once the pile holds this many litres.
@export var pile_litres: float = 240.0
## Spots players marked for diggers (right-click the ice) waiting at once.
@export var max_marks: int = 6

@export_group("Dig marks")
## Right-clicking within this distance (m) of a mark takes it away.
@export var mark_remove_distance: float = 1.5

@export_group("Hauler")
## A hauling bear walks to the digger bear (or Ice Robot) with the most ice
## waiting, climbs down, picks up to haul_litres and carries it to the bear
## shop (Avery). It only sets out for at least min_trip_litres.
@export var haul_litres: float = 60.0
@export var min_trip_litres: float = 15.0
## Walking (m/s on the ice), climbing (m/s on a ladder) and loading (s).
@export var walk_speed: float = 2.4
@export var climb_speed: float = 1.2
@export var pickup_seconds: float = 2.0
## A bore deeper than MachineConfig.ladder_min_height gets a ladder from the
## hauler. It stands this far in from the bore's wall (m), and is replaced
## by a longer one once the digger is this much deeper than its foot (m).
@export var ladder_wall_gap: float = 0.15
@export var ladder_redo_depth: float = 1.0

@export_group("Pathfinding")
## Walking bears find their way over the ice (WorkerPath, Avery): grid
## square size (m), the biggest step up or down they take in their stride
## (m), and the extra metres of walking each metre of a bigger step costs,
## so they go around holes and cliffs unless going around is much longer.
@export var path_cell: float = 0.5
@export var path_max_step: float = 0.7
@export var path_climb_penalty: float = 10.0
## The search may stray this far (m) outside the box around start and goal,
## and gives up (straight line) after this many grid squares.
@export var path_margin: float = 8.0
@export var path_max_cells: int = 6000

@export_group("Operator")
## Each bear running the conveyor line adds this to the blocks' price
## multiplier, for up to max_operators bears.
@export var operator_bonus: float = 0.25
@export var max_operators: int = 2
