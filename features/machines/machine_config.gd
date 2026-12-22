class_name MachineConfig
extends Resource
## Tunable numbers for the pit machines (ladders, bucket lift, ice compactor).
## Edit data/pit/machine_config.tres. Must NOT contain logic.

@export_group("Ladders")
## How many ladders the team can have standing at once.
@export var max_ladders: int = 6
## Ladders reach this far above the ice surface, so you can step off at the top.
@export var ladder_top_extra: float = 1.0
## Ladders shorter than this are refused (you are already near the top).
@export var ladder_min_height: float = 1.5
## A ladder leans this far behind its foot spot (m), so you climb from in front.
@export var ladder_offset: float = 0.45
## Ladders hauler bears stand in bores so they can reach a digger
## (WorkerService). They don't count toward max_ladders.
@export var max_bear_ladders: int = 10

## Litres of ice from your pack that build a ladder.
@export var ladder_build_litres: float = 10.0

@export_group("Bucket lift")
## Shop upgrade that unlocks the lift (data/upgrades/pit/).
@export var lift_upgrade: StringName = &"bucket_lift"
## Where the lift's arm hangs the bucket, (x, z) from the camp centre (the
## same spot in every pit size).
@export var lift_from_camp: Vector2 = Vector2(6.4, 0.0)
## Litres one trip can carry.
@export var bucket_capacity: float = 150.0
## Seconds for one trip up (and the same back down), plus this per metre of depth.
@export var trip_base_seconds: float = 2.0
@export var trip_seconds_per_metre: float = 0.6

@export_group("Ice compactor")
## Shop upgrade that unlocks the compactor.
@export var compactor_upgrade: StringName = &"ice_compactor"
## Loose ice is pressed to 1/ratio of its space (worth the same).
@export var compact_ratio: float = 2.5
## Litres of ice from your pack that build it (and move it: it is built again).
@export var compactor_build_litres: float = 30.0

@export_group("Rescue tether")
## Shop upgrade that unlocks the tether (data/upgrades/pit/).
@export var tether_upgrade: StringName = &"rescue_tether"
## How fast the tether pulls you up (m/s).
@export var tether_speed: float = 4.0
## Below the surface by less than this, the tether isn't needed (m).
@export var tether_min_depth: float = 1.0
