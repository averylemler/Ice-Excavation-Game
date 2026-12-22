class_name CaveInConfig
extends Resource
## Tunable numbers for cave-ins and support beams. Edit
## data/cave_ins/cave_in_config.tres. Read-only at runtime.

@export_group("Cave-ins")
## Cave-ins only happen this deep (m below the original ice surface) or deeper.
@export var from_depth: float = 7.0
## The host checks every player this often (s).
@export var check_seconds: float = 5.0
## Chance per check that the roof over a player starts to give way.
@export var chance_per_check: float = 0.07
## Ice this close above a player's feet (m) counts as a roof. Open pit = no roof.
@export var roof_height: float = 3.2
## Seconds of creaking and spreading cracks before the roof comes down: time
## to notice, open the build menu and stand a beam, or run (Avery: 3 was too few).
@export var warning_seconds: float = 12.0
## Seconds the ice is seen falling before it fills the spot.
@export var fall_seconds: float = 2.8
## The screen of a caught player goes black over this many seconds, ending as
## the last ice lands; then it stays black for buried_seconds before the
## game-over card.
@export var blackout_seconds: float = 0.5
@export var buried_seconds: float = 0.6
## Radius (m) of the rubble that fills the spot.
@export var rubble_radius: float = 1.5
## No new cave-in near the same player for this long (s).
@export var cooldown_seconds: float = 45.0
## A player this close (m) to the spot the roof falls on is crushed; further
## out but still inside the rubble they are buried and suffocate. Both die.
@export var crush_radius: float = 0.8
## Share of the pack's ice lost by a player caught under the rubble.
@export var pack_lost: float = 0.5
## No cave-in this close (m) to a find's soft zone (its hollow must stay clear).
@export var find_clearance: float = 1.0

@export_group("Support beams")
## A standing beam stops cave-ins within this distance (m).
@export var beam_radius: float = 5.0
## Tallest roof a beam can hold up (m above the floor).
@export var beam_max_height: float = 4.0
## Litres of ice from your pack that build a beam.
@export var beam_build_litres: float = 12.0
## Beams digger bears stand on their own (WorkerService) where their bore
## opens under an ice roof. They don't count toward the team's beams.
@export var max_bear_beams: int = 12

@export_group("Cave-in effects")
## The last share of the warning (0..1) counts as urgent: faster creaks, more falling ice.
@export var urgent_share: float = 0.4
## Cracks over the roof, and as many down the walls.
@export var crack_count: int = 7
@export var crack_width: float = 0.014
@export var crack_color: Color = Color(0.72, 0.9, 1.0)
## Seconds between creaks at the start and at the end of the warning.
@export var creak_seconds: Vector2 = Vector2(2.2, 0.6)
## Blocks of ice that come down, and their smallest and largest size (m).
@export var block_count: int = 64
@export var block_size: Vector2 = Vector2(0.28, 0.7)
## Camera shake (m) at the end of the warning and while the ice falls.
@export var warning_shake: float = 0.012
@export var fall_shake: float = 0.07
## The shake is felt this far away (m).
@export var shake_radius: float = 8.0
