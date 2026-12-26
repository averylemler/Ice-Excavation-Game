class_name AudioConfig
extends Resource
## Numbers for when and how sounds play: steps, digging, wind, machines and
## bears. How loud one sound is lives in its own SoundDefinition.
## Edit data/audio/audio_config.tres. Must NOT contain logic.

const PATH: String = "res://data/audio/audio_config.tres"

@export_group("Digging")
## How much a tool's hit_pitch bends its hit sound (0 = not at all, 1 = fully).
@export var tool_pitch_strength: float = 0.35
## Volume change when the ice was too hard for the tool.
@export var too_hard_db: float = -7.0
## Pitch when the ice was too hard for the tool: a thin "tink".
@export var too_hard_pitch: float = 1.45
## Litres of loose ice that must break free in one hit for the big crack.
@export var crack_litres: float = 8.0
## Seconds a power tool's motor runs on after its last stroke.
@export var motor_hold: float = 0.22
@export_group("Steps")
## Metres per step = stride_base + stride_per_speed x speed (m/s).
@export var stride_base: float = 0.7
@export var stride_per_speed: float = 0.25
## Metres climbed per step on a ladder or rope.
@export var ladder_stride: float = 0.45
## Volume change of steps while crouched or slow.
@export var quiet_step_db: float = -8.0
## Slower than this (m/s) counts as quiet.
@export var quiet_speed: float = 2.2
## Falling at least this fast (m/s) before touching down makes a landing thud.
@export var land_speed: float = 3.2
## Falling this fast (m/s) lands at full volume.
@export var land_full_speed: float = 9.0
@export_group("Wind and ambience")
## Seconds the wind and pit air take to follow you.
@export var ambience_follow: float = 1.5
## Wind has died away this many metres below the rim.
@export var wind_gone_depth: float = 9.0
## The hollow pit air is at full strength this many metres down.
@export var pit_air_depth: float = 7.0
## Echo in the open and deep in the pit (0..1).
@export var echo_at_top: float = 0.02
@export var echo_deep: float = 0.28
## The echo is full this many metres down.
@export var echo_depth: float = 12.0
## Seconds between far-off drips deep in the pit (shortest, longest). Only
## drips: creaking ice always means a cave-in is coming.
@export var drip_seconds: Vector2 = Vector2(7.0, 22.0)
## Volume of the wind inside the tent.
@export var tent_db: float = -12.0
## Volume of the wind and pit air behind the title screen.
@export var title_db: float = -6.0
@export_group("Machines")
## Seconds a machine's hum takes to fade in or out.
@export var loop_fade: float = 0.35
## At most this many machine hums at once (the nearest ones).
@export var max_loops: int = 10
## Seconds a belt keeps running after its last load.
@export var belt_hold: float = 6.0
@export_group("Bears")
## Metres a bear walks per step.
@export var bear_stride: float = 0.85
## Seconds between strokes of a digging or building bear.
@export var bear_work_seconds: float = 0.7
## Seconds between a bear's grunts (shortest, longest).
@export var bear_grunt_seconds: Vector2 = Vector2(9.0, 26.0)
## A bear greets you when you come this close (m) after being further away.
@export var bear_greet_distance: float = 3.5
## Seconds before the same bear greets you again.
@export var bear_greet_seconds: float = 45.0


## The shared numbers.
static func shared() -> AudioConfig:
	return load(PATH) as AudioConfig
