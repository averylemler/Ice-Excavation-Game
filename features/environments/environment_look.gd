class_name EnvironmentLook
extends Resource
## Everything that makes one of the five environments look like itself: names,
## ice colours, sky, land, and which finds belong to it. One .tres per
## environment in data/environments/looks/. Must NOT contain logic.

@export var id: StringName = &""
## Place in the story, 0 (blue) to 4 (pink).
@export var order: int = 0
@export var site_name: String = ""
## What Bearville is called here.
@export var town_name: String = ""
@export var city_name: String = ""
## The bear frozen in the lost city, and its model.
@export var lost_bear_name: String = ""
@export var lost_bear: PackedScene
@export_group("Ice")
## Names of the 7 ice layers, top to bottom.
@export var layer_names: PackedStringArray = PackedStringArray()
## Ice colours of the 7 layers, top to bottom.
@export var layer_colors: PackedColorArray = PackedColorArray()
@export_group("Finds")
## The 25 finds of this pit, by SpecimenDefinition id.
@export var find_ids: Array[StringName] = []
@export_group("Sky")
@export var sky_top: Color = Color(0.3, 0.5, 0.8)
@export var sky_horizon: Color = Color(0.8, 0.88, 0.95)
@export var fog_color: Color = Color(0.8, 0.88, 0.95)
@export var fog_density: float = 0.0012
@export var sun_yaw_degrees: float = 30.0
@export var sun_pitch_degrees: float = -30.0
@export var sun_color: Color = Color.WHITE
@export var sun_energy: float = 1.2
@export var ambient_energy: float = 0.6
## Northern lights over the site.
@export var has_aurora: bool = false
@export_group("Lost city")
## Light inside the cavern and in its windows.
@export var cave_fog: Color = Color(0.09, 0.2, 0.36)
@export var window_color: Color = Color(1.0, 0.77, 0.42)
@export var cloth_color: Color = Color(0.6, 0.12, 0.15)
@export_group("Layouts")
@export var scenery: EnvironmentLayout
@export var town: EnvironmentLayout
@export var city: EnvironmentLayout
