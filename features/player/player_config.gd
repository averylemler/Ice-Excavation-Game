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
