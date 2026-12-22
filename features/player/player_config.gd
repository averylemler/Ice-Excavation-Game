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
## On a ladder or rope, W climbs down while you look down more than this (radians).
@export var ladder_look_down: float = 0.35
@export_group("Moving near ice")
## IceMover takes over from move_and_slide() with ice this close (m).
@export var ice_near_margin: float = 0.1
## Gap (m) within which a surface counts as touched.
@export var ice_skin: float = 0.01
## Longest single step (m): well under the body's radius, so a fast fall
## can't jump through the ice.
@export var ice_step: float = 0.12
## Times per step the body may be pushed out of what it overlaps.
@export var ice_push_tries: int = 4
## Overlap (m) that may be left after that; more = it doesn't fit, stay put.
@export var ice_max_overlap: float = 0.015
## Walking follows the ground down drops up to this (m).
@export var ice_floor_snap: float = 0.1
@export_group("Crouch")
## Standing: body (capsule) height and eye height, m.
@export var stand_height: float = 1.8
@export var stand_eye_height: float = 1.6
## Crouching (hold Ctrl): body height and eye height, m.
@export var crouch_height: float = 1.0
@export var crouch_eye_height: float = 0.8
## Walking speed while crouched, m/s.
@export var crouch_speed: float = 1.8
## How fast the eyes move between the two heights, m/s.
@export var crouch_eye_speed: float = 5.0
