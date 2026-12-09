class_name ColdConfig
extends Resource
## Tunable numbers for the deep cold (Avery: it gets really cold down there;
## the Insulated Jacket helps). Edit data/cold/cold_config.tres.

## Warmth when fully warm.
@export var max_warmth: float = 100.0
## Below this depth (m under the original ice surface) warmth drains.
@export var start_depth: float = 7.0
## Warmth lost per second just below start_depth, plus this much more per
## metre deeper (times the team's cold_drain stat: jackets lower it).
@export var drain_at_start: float = 0.3
@export var drain_per_metre: float = 0.035
## Warmth regained per second above start_depth.
@export var recover_per_second: float = 8.0
## Below this warmth you walk slower and the screen frosts over.
@export var chilly_below: float = 30.0
## Walking speed at zero warmth (share of normal).
@export var slowest_speed: float = 0.55
## Seconds at zero warmth before you hurry back to camp to warm up.
@export var freeze_seconds: float = 6.0
## Warmth after hurrying back to camp.
@export var warmth_after_freeze: float = 60.0
