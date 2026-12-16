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

@export_group("Hauler")
## A hauling bear carries this many litres out of the fullest robot bin (to
## the hopper, or the store without one) every haul_seconds.
@export var haul_litres: float = 40.0
@export var haul_seconds: float = 6.0

@export_group("Operator")
## Each bear running the conveyor line adds this to the blocks' price
## multiplier, for up to max_operators bears.
@export var operator_bonus: float = 0.25
@export var max_operators: int = 2
