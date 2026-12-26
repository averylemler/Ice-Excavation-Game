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
## Size of a worker bear (the trader is VillageConfig.bear_model_scale; 0.85 is 1.87 m tall).
@export var bear_scale: float = 0.75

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

@export_group("Staircase")
## Diggers dig a staircase of ladders, not a straight shaft (WorkerStairs):
## stages this tall (m), each moved stair_shift (m) across from the last,
## turning a quarter each time, leaving the floor above as a landing.
@export var stair_stage_height: float = 2.5
@export var stair_shift: float = 0.7

@export_group("Digging out finds")
## Digger bears dig toward the nearest find (WorkerDiggers). Digging out a
## find goes this many times faster than a plain bore, so a find is dug out
## in minutes, not hours.
@export var find_dig_multiplier: float = 4.0
## The columns around a find start this far above the top of its ice block (m).
@export var find_headroom: float = 0.6

@export_group("Dig marks")
## Right-clicking within this distance (m) of a mark takes it away.
@export var mark_remove_distance: float = 1.5

@export_group("Hauler")
## A hauling bear walks to the digger bear (or Block Compactor) with the most
## ice waiting, climbs down, picks up to haul_litres and carries it to the bear
## shop (Avery). It only sets out for at least min_trip_litres.
@export var haul_litres: float = 60.0
@export var min_trip_litres: float = 15.0
## A hauler carries a whole sawn block left on the floor up to this big (L,
## more with Hauling Sledges) to the bear shop; bigger ones need sawing.
@export var loose_block_litres: float = 200.0
## Walking (m/s on the ice), climbing (m/s on a ladder) and loading (s).
@export var walk_speed: float = 2.4
@export var climb_speed: float = 1.2
@export var pickup_seconds: float = 2.0
## A bore deeper than MachineConfig.ladder_min_height gets a ladder from the
## hauler. It stands this far in from the bore's wall (m), and is replaced
## by a longer one once the digger is this much deeper than its foot (m).
@export var ladder_wall_gap: float = 0.15
@export var ladder_redo_depth: float = 1.0

## Haulers tip ice into the bucket lift when both the ice and the bucket are
## at least this deep (m) and the whole way between them is too, so they only
## use it where it saves them the climb out. They stop this far from it (m).
@export var lift_min_depth: float = 2.0
@export var lift_stand_gap: float = 0.9

@export_group("Operator")
## Each bear running the conveyor line adds this to the blocks' price
## multiplier, for up to max_operators bears.
@export var operator_bonus: float = 0.25
@export var max_operators: int = 2

@export_group("Artist")
## The shop upgrade that lets a bear be the artist (Avery), and how many can.
@export var artist_upgrade: StringName = &"bear_artist"
@export var max_artists: int = 1
## Clear ice (L) in one sculpture (one block), and seconds to carve it.
@export var sculpture_litres: float = 200.0
@export var sculpt_seconds: float = 90.0
## A sculpture sells for this many times what its clear ice would.
@export var sculpture_value_multiplier: float = 2.5
## Finished sculptures that wait beside the polisher before the artist stops,
## and spots for them along the street in Bearville.
@export var sculptures_waiting: int = 3
@export var town_sculptures: int = 8

@export_group("Paths")
## Bears find their way on a grid of cells this wide (m, WorkerPaths). They
## step up or down at most path_max_step (m) between cells; more is a ladder,
## which costs path_ladder_cost (m of walking) unless one already stands
## there. With no way through open air within path_max_cells the bear
## doesn't go (it never walks through ice).
@export var path_cell: float = 0.5
@export var path_max_step: float = 0.7
@export var path_ladder_cost: float = 8.0
@export var path_max_cells: int = 12000
## Path searches are spread over frames, this long (ms) in each.
@export var path_ms_per_frame: float = 3.0
## Searches stay within this far (m) of the box around both ends of a walk.
@export var path_margin: float = 10.0
## A bear stands only where this much open air is above the ice (m). Columns
## are read top down every path_scan_step (m), from path_scan_above (m) over
## the pit's surface (mounds).
@export var path_headroom: float = 1.3
@export var path_scan_step: float = 0.25
@export var path_scan_above: float = 3.0
## The boardwalk from the camp deck toward the museum: half its width, and
## how far past the rim it runs (m). Bears walk on it at deck height.
@export var boardwalk_half_width: float = 0.9
@export var boardwalk_past_rim: float = 6.0
