class_name SurvivalConfig
extends Resource
## Tunable numbers for dying and sleeping (Avery: nights are deadly without
## a jacket, ice can collapse on you, and you can sleep through the night in
## the tent). Edit data/survival/survival_config.tres. Read-only at runtime.
## (How fast the night's cold drains warmth is in data/cold/cold_config.tres;
## how close a cave-in must be to crush you is in data/cave_ins/cave_in_config.tres.)

@export_group("Sleeping bag")
## Where the sleeping bag lies, in the camp props' space (the tent stands at
## its origin; its floor is about 0.2 m up), and which way it points (degrees around up).
@export var bag_spot: Vector3 = Vector3(0.3, 0.2, 0.0)
@export var bag_degrees: float = 90.0
## Size of the bag (length along its direction, height, width), metres.
@export var bag_size: Vector3 = Vector3(1.9, 0.16, 0.75)
@export var bag_color: Color = Color(0.72, 0.18, 0.14)
@export var pillow_color: Color = Color(0.9, 0.86, 0.76)

@export_group("Sleeping")
## You may get into the bag this many seconds before sunset, and all night.
@export var sleep_before_sunset: float = 90.0
## Seconds the screen takes to go dark (and to come back in the morning).
@export var fade_seconds: float = 1.2
## Seconds the screen stays dark in the morning before fading back in.
@export var morning_hold_seconds: float = 1.0
## How dark the screen is while you lie waiting for friends to get in bed.
@export var waiting_darkness: float = 0.8

@export_group("Game over")
## Seconds the screen takes to fade to the game-over card.
@export var death_fade_seconds: float = 1.5
## Colour the screen fades to on death.
@export var death_color: Color = Color(0.05, 0.02, 0.04, 0.88)
