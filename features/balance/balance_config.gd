class_name BalanceConfig
extends Resource
## Guesses about how PEOPLE play, for the balance scorecard's simulated
## players. The game's own numbers (prices, tools, layers, bears, robots) are
## never copied here: BalanceWorld reads them from the game's data files.
## Edit data/balance/balance_config.tres. Must NOT contain logic.

@export_group("Runs")
## Pits played per play style (each with its own seed, so other finds).
@export var pits_per_style: int = 8
@export var first_seed: int = 1001
## A playthrough that isn't finished after this many hours stops.
@export var max_hours: float = 60.0
## Longest step of the simulation (s).
@export var step_seconds: float = 30.0

## A relaxed player takes this many times longer over everything than a
## focused one (bears and robots don't slow down).
@export var relaxed_slowness: float = 2.0

@export_group("Digging")
## Share of the time spent digging that the tool is really swinging (the rest
## is aiming, stepping and looking around).
@export var swing_share: float = 0.7
## The same, right beside a find.
@export var careful_swing_share: float = 0.5
## Share of a normal chip that a careful chip beside a find takes: half of it
## hits air or the find.
@export var careful_chip_share: float = 0.5
## How fast (m/s) a player draws a saw line, on top of the saw's own cut.
@export var saw_draw_speed: float = 1.0
## Floor (m2) of the shaft a player digs to go down, big enough to climb out of.
@export var shaft_area: float = 3.0
## Cross-section (m2) of a tunnel dug sideways to a find.
@export var tunnel_area: float = 2.4
## Width (m) of the trench a player digs around a find to work on it.
@export var trench_width: float = 0.6
## Extra digging spent looking for a find with no scanner, and per scanner level.
@export var search_extra: PackedFloat32Array = PackedFloat32Array([0.6, 0.3, 0.15, 0.0])
## Extra seconds per find: spotting it, walking round it, watching it fly to the museum.
@export var find_seconds: float = 60.0
## Condition (0..1) a find is freed at.
@export var find_condition: float = 0.85
## Presses on the ice compactor before a player goes to sell.
@export var compactor_presses: int = 3
## Seconds per press, walk to the compactor included.
@export var compactor_press_seconds: float = 5.0

@export_group("Trips")
## Seconds spent at the shop per visit (selling, reading, buying).
@export var shop_seconds: float = 12.0
## Seconds to load the bucket lift once.
@export var lift_load_seconds: float = 3.0
## Metres walked in the pit to the bucket lift.
@export var lift_walk: float = 8.0
## A player walks to the shop to buy something at most this often (s).
@export var shop_every: float = 180.0
## Metres between a hopper beside the rim and the bear shop.
@export var hopper_to_shop: float = 14.0
## Trips from the hopper to the shop per visit, before going back to dig.
@export var hopper_trips: int = 3
## Metres of belt in a line from the hopper to the shop.
@export var belt_metres: float = 20.0

@export_group("Bears")
## Share of a hauler's climb it still walks when the bucket lift is there.
@export var haul_climb_with_lift: float = 0.25
