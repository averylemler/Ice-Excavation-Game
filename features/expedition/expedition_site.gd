class_name ExpeditionSite
extends Resource
## One place an expedition can dig (Avery: after the final find, a new
## expedition in a new location). Names it and sets the sky, fog and sun, so
## each site looks different. Read-only data in data/expedition/sites/.
## Must NOT contain logic.

@export var id: StringName = &""
@export var display_name: String = ""
## One line shown when the expedition starts and in the Expedition tab.
@export_multiline var blurb: String = ""
@export_group("Look")
## Sky colours (ProceduralSkyMaterial top and horizon) and the fog colour.
@export var sky_top: Color = Color(0.2, 0.4, 0.72)
@export var sky_horizon: Color = Color(0.72, 0.8, 0.9)
@export var fog_color: Color = Color(0.75, 0.82, 0.9)
## Sun direction: turn around the up axis and height above the horizon (degrees).
@export var sun_yaw_degrees: float = -30.0
@export var sun_pitch_degrees: float = -40.0
## Sun colour and brightness.
@export var sun_color: Color = Color(1.0, 0.96, 0.9)
@export var sun_energy: float = 1.0
