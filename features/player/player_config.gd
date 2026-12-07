class_name PlayerConfig
extends Resource
## Tunable movement numbers. Edit data/player_config.tres.

@export var walk_speed: float = 4.0
@export var sprint_speed: float = 6.5
@export var acceleration: float = 30.0
@export var jump_velocity: float = 4.5
@export var gravity: float = 12.0
## Radians of turn per pixel of mouse movement.
@export var mouse_sensitivity: float = 0.0025
## How far the player can reach to press E on things, in metres.
@export var interact_reach: float = 2.5
## Ledges up to this height (m) are walked up without jumping (carved steps).
@export var step_height: float = 0.45
## Ledges up to this height (m) can be climbed by holding jump against them,
## so a player can always get out of a pit they dug. See BUGS B-005.
@export var mantle_height: float = 1.4
## Seconds a full-height climb takes.
@export var mantle_time: float = 0.35
## After a failed ledge search, wait this long (s) before searching again.
## Searching every physics tick while pressed against ice was slow (BUGS B-006).
@export var climb_check_interval: float = 0.1
## Climbing speed on a ladder (open pit), m/s.
@export var ladder_climb_speed: float = 2.6
