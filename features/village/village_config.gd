class_name VillageConfig
extends Resource
## Tunable numbers for the polar bear's ice stand and igloo village.
## Edit data/village/village_config.tres. Read-only at runtime.

@export_group("Building pace")
## Dollars of ice the bear must buy before it builds its first building.
@export var first_building_dollars: float = 60.0
## Each next building needs this many times the dollars of the one before.
@export var building_growth: float = 1.42
## The order buildings go up in. Ids: igloo, big_igloo, ice_house, tower,
## great_hall. After the last entry the list repeats from repeat_from.
@export var plan: Array[StringName] = []
@export var repeat_from: int = 0
## The village stops growing after this many buildings (rows are full).
@export var max_buildings: int = 35
## A bear family moves in next to every Nth building (1 = every building).
@export var family_every: int = 3

@export_group("Ice colours")
## Colour of the ice blocks from each pit layer, top to bottom (same order as
## PitConfig.layers). Missing entries use the last colour.
@export var layer_colors: Array[Color] = []
## Layers at or below this index glow a little (deep, magical ice).
@export var glow_from_layer: int = 5
@export var glow_energy: float = 0.6

@export_group("Where the village is")
## Direction from the camp to the village, degrees (0 = +x, 90 = +z).
@export var direction_degrees: float = 45.0
## Distance (m) past the pit rim to the first row of buildings.
@export var first_row_past_rim: float = 4.0
## Distance (m) between rows, and between plots in a row.
@export var row_spacing: float = 5.0
@export var plot_spacing: float = 4.5
## Plots in the first row; each next row gets one more.
@export var first_row_plots: int = 4
## Width (m) of the empty street down the middle the bear walks along.
@export var street_width: float = 2.0

@export_group("Zipline and stand")
## Stand position on the camp deck (x, z) relative to the camp centre.
@export var stand_on_deck: Vector2 = Vector2(3.2, 2.8)
## Zipline pole on the deck (x, z), and its height above the deck.
@export var deck_pole_on_deck: Vector2 = Vector2(4.9, 4.9)
@export var deck_pole_height: float = 4.6
## Village pole: metres past the rim, and its height above the snow.
@export var village_pole_past_rim: float = 1.5
@export var village_pole_height: float = 4.0
## How far the rope sags in the middle (m).
@export var rope_sag: float = 0.35

@export_group("Models")
## Tripo models (origin at the feet, facing +z). Empty = placeholder shapes.
@export var bear_model: PackedScene
## Scale for the bear model (it is 2.2 m tall; the stand and zipline fit 1.75 m).
@export var bear_model_scale: float = 0.8
@export var stand_model: PackedScene
## Scale for the stand model (x, y, z), so the bear fits behind its counter.
@export var stand_model_scale: Vector3 = Vector3.ONE

@export_group("Bear")
## Walking speed (m/s), zipline speed (m/s), pole climbing speed (m/s).
@export var walk_speed: float = 1.6
@export var zip_speed: float = 5.0
@export var climb_speed: float = 1.5
## Seconds the bear spends building one building (blocks appear one by one).
@export var build_seconds: float = 6.0
## Seconds the bear waits at the stand before leaving to build.
@export var leave_delay: float = 1.0
