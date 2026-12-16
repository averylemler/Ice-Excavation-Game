class_name DayNightConfig
extends Resource
## Tunable numbers for the day and night cycle (Avery: 12 minutes of day,
## then 12 minutes of night). Edit data/daynight/day_night_config.tres.
## Colours here are the night look; the day look is each expedition site's
## own sky, fog and sun (data/expedition/sites/*.tres).
## Must NOT contain logic.

@export_group("Clock")
## Seconds of play from sunrise to sunset, and from sunset to sunrise.
@export var day_seconds: float = 720.0
@export var night_seconds: float = 720.0
## Seconds the light takes to change at dusk and at dawn (half before the
## sunset or sunrise moment, half after).
@export var twilight_seconds: float = 120.0
## Where a brand new game starts, in seconds after sunrise (a fresh morning).
@export var start_seconds: float = 60.0
## The host sends the time to the other players this often (seconds), so
## clocks that drift a little are pulled back together.
@export var sync_seconds: float = 10.0
## The HUD shows a message this many seconds before sunset.
@export var dusk_warning_seconds: float = 60.0

@export_group("Sun")
## How low the sun is drawn at sunrise and sunset (degrees above the
## horizon; a little above 0 so the camp stays lit). At noon it is as high
## as the expedition site's own sun.
@export var sun_low_height: float = 6.0
## How far (degrees) the sun swings left and right of the site's sun direction
## between sunrise and sunset.
@export var sun_swing_degrees: float = 80.0
## Colour of a low sun (blended in near sunrise and sunset).
@export var low_sun_color: Color = Color(1.0, 0.62, 0.35)
## Sky horizon colour at sunset and sunrise.
@export var twilight_horizon: Color = Color(0.95, 0.55, 0.38)

@export_group("Night")
## The moon: colour, brightness and height above the horizon (degrees).
@export var moon_color: Color = Color(0.62, 0.72, 1.0)
@export var moon_energy: float = 0.22
@export var moon_height: float = 40.0
## Night sky (top, horizon, ground) and fog colours.
@export var night_sky_top: Color = Color(0.01, 0.02, 0.06)
@export var night_sky_horizon: Color = Color(0.05, 0.08, 0.16)
@export var night_ground: Color = Color(0.04, 0.05, 0.09)
@export var night_fog: Color = Color(0.05, 0.07, 0.13)
## How much of its daytime glow the ice keeps at night (the "light through
## the ice" in features/ice/ice.gdshader, uniform sky_light).
@export var night_ice_glow: float = 0.12
## Warm lanterns at camp that light up at night: brightness and reach (m).
@export var lantern_energy: float = 2.2
@export var lantern_range: float = 14.0
@export var lantern_color: Color = Color(1.0, 0.72, 0.42)
## Colour of the posts the lanterns hang on.
@export var lantern_pole_color: Color = Color(0.3, 0.2, 0.13)
## Where the lanterns hang (world metres; the camp is always at the origin).
@export var lantern_spots: PackedVector3Array = PackedVector3Array([
	Vector3(4.0, 2.4, 4.0), Vector3(-4.0, 2.4, 4.0), Vector3(4.0, 2.4, -4.0), Vector3(-4.0, 2.4, -4.0)])
## How often (seconds) the sky and sun are redrawn (redrawing the sky every
## frame costs; the sun moves less than a degree a second).
@export var look_update_seconds: float = 0.25
