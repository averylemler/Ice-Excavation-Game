class_name RappelConfig
extends Resource
## Tunable numbers for rappel ropes (hooks on the pit rim with a rope hanging
## down). Edit data/pit/rappel_config.tres. Must NOT contain logic.

## Shop upgrade that unlocks the hooks (data/upgrades/pit/).
@export var upgrade: StringName = &"rappel_hooks"
## How many ropes the team can have hanging at once.
@export var max_ropes: int = 4
## Climbing speed on a rope, up and down (m/s). Ladders are 2.6.
@export var climb_speed: float = 6.0
## A rope needs at least this drop below the hook (m).
@export var min_drop: float = 2.0
## How far from you, the way you point, to look for the edge (m).
@export var edge_search: float = 6.0
## Litres of ice from your pack that build a rope.
@export var rope_build_litres: float = 8.0
## The rope's climb zone reaches this far above the hook, so you can step off.
@export var top_extra: float = 1.0
