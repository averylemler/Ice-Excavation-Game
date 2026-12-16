class_name HeadlampConfig
extends Resource
## Tunable numbers for the player's lights deep in the pit (Avery: you
## shouldn't see more than a few metres down, and an upgrade or two should
## give you lights). Edit data/headlamp/headlamp_config.tres.

## The lights switch on when your eyes are this far (m) below the original
## ice surface, and off again above it (no lamp spot on the ice in daylight).
@export var on_below: float = 1.0
## ...and anywhere once it is this dark outside (DayNightService.darkness(),
## 0 = day, 1 = night), so you can see at night on the surface too.
@export var on_at_darkness: float = 0.6
## Faint light around you with no lamp (your eyes getting used to the dark),
## so you can always see what you're chipping: range (m) and energy.
@export var glow_range: float = 2.5
@export var glow_energy: float = 0.35
@export var glow_color: Color = Color(0.75, 0.85, 1.0)
## One entry per headlamp level (stat `headlamp` = 1, 2, ...): how far the
## beam reaches (m), how bright it is, and its cone angle (degrees).
@export var lamp_ranges: PackedFloat32Array = PackedFloat32Array([7.0, 14.0])
@export var lamp_energies: PackedFloat32Array = PackedFloat32Array([2.0, 3.5])
@export var lamp_angles: PackedFloat32Array = PackedFloat32Array([32.0, 45.0])
@export var lamp_color: Color = Color(1.0, 0.95, 0.85)
## Seconds the lights take to fade on or off.
@export var fade_seconds: float = 0.4
