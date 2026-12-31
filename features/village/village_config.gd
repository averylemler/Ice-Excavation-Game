class_name VillageConfig
extends Resource
## Tunable numbers for the polar bear's ice stand and Bearville, its town.
## Edit data/village/village_config.tres. Read-only at runtime.

@export_group("Building pace")
## Litres of ice the bear must buy before it builds the first building, so
## the town grows with how much ice the team digs (Avery).
@export var first_building_litres: float = 500.0
## Each next building needs this many times the litres of the one before
## (bigger tools dig much faster later on). With 500 L and 1.12 the 41
## buildings take about 430,000 L (Avery: a bigger town that takes longer).
@export var building_growth: float = 1.12
## How many buildings the bear can finish with ice no deeper than each layer
## (same order as PitConfig.layers), so the town grows over the whole dig,
## not in the first few metres (Avery: 9 buildings at 6 m was too fast; then
## Firn ran out long before Glacier Ice, so each layer now has about 6).
## Past the cap the bear waits on the last stage of the next building until
## it buys deeper ice; litres sold meanwhile are kept only up to that
## building's cost, so the next layer's buildings need the next layer's ice
## (BUGS B-029). Empty = no cap.
@export var buildings_per_layer: PackedInt32Array = PackedInt32Array()
## Every building of the town, in the order the bear builds them. The town is
## finished after the last one. Homes: igloo, big_igloo, ice_house. Special
## buildings (each once, at its own spot): fire_pit, town_square, ice_tower,
## lodge, great_hall. From Blue Ice down also tall ones (at tall_spots):
## townhouse, apartments, clock_tower, high_rise, skyscraper, crystal_tower,
## frost_spire, and the stadium that finishes the town.
@export var plan: Array[StringName] = []
## The bear rides over to build once it has this many pounds of ice stored
## toward the next building (Avery: 1000 lbs was too rarely, 500 lbs too
## often, so in between), so every few sales, not after each one, and not only after a
## whole stage of a big building. It also goes whenever a building is paid off.
@export var trip_lbs: float = 750.0
## While the next building waits for deeper ice, the bear builds it no
## further than this share (0..1), so it can't look finished.
@export var waiting_fraction: float = 0.75
## A bear family moves in next to every Nth home (1 = every home).
@export var family_every: int = 3

@export_group("Ice colours")
## Colour of the ice blocks from each pit layer, top to bottom (same order as
## PitConfig.layers). Missing entries use the last colour.
@export var layer_colors: Array[Color] = []
## Layers at or below this index glow a little (deep, magical ice).
@export var glow_from_layer: int = 5
@export var glow_energy: float = 0.6

@export_group("Where the town is")
## Direction from the camp to the town, degrees (0 = +x, 90 = +z).
@export var direction_degrees: float = 45.0
## Distance (m) past the pit rim to the middle of the town square.
@export var centre_past_rim: float = 15.0
## Radius (m) of the paved town square around the fire pit.
@export var square_radius: float = 4.0
## Rings of homes around the square: radius (m) and how many spots each has.
## Spots near the street (toward the camp) and near a special building stay empty.
@export var ring_radii: PackedFloat32Array = PackedFloat32Array([8.5, 14.0])
@export var ring_spots: PackedInt32Array = PackedInt32Array([10, 16])
## Half the width (degrees) of the street gap toward the camp.
@export var street_half_angle: float = 22.0
## Sculptures along the street: this far (m) from its middle, and from one pair to the next.
@export var street_side: float = 2.3
@export var street_spacing: float = 2.4
## Where each special building stands: x = radius from the square's middle
## (m), y = angle in degrees (0 = toward the camp, 180 = the far side).
@export var special_spots: Dictionary[StringName, Vector2] = {}
## Where the tall buildings stand (same numbers; + degrees = to the left as
## you face the town from the pit): the first of a kind takes its first spot,
## and so on. Low ones at the sides, the highest behind the town, so they
## make a skyline from the pit and hide nothing.
@export var tall_spots: Dictionary[StringName, PackedVector2Array] = {}
## Lanes the bear walks round the square between the rings of buildings:
## radius (m), from the inside out.
@export var lane_radii: PackedFloat32Array = PackedFloat32Array([11.0, 16.7, 25.8])
## Directions (degrees) in which every lane is joined to the next one out.
@export var lane_links: PackedFloat32Array = PackedFloat32Array([78.0, 165.0, -163.0])

@export_group("Lampposts and posters")
## With Town Street Lamps the town starts with this many lampposts (along the
## street and around the square) ...
@export var first_lamps: int = 5
## ... and gets one more beside every Nth building the bear finishes.
@export var lamp_every: int = 3
## Lampposts keep at least this far (m) from each other,
@export var lamp_spacing: float = 5.0
## this far from walls, and this far from the paths the bear walks.
@export var lamp_wall_gap: float = 0.6
@export var lamp_path_gap: float = 0.7
## With Recruiting Posters every Nth lamppost carries a poster on both sides (the lodge
## has two on its front wall), hung this high (m).
@export var poster_lamp_every: int = 3
@export var poster_height: float = 1.55

@export_group("Stand and town pole")
## The bear's stand (the shop that buys ice) is at the pit's edge (Avery):
## this far (m) past the rim ...
@export var stand_past_rim: float = 4.0
## ... and this far (m, along the rim) to the right of the town's street as
## you face Bearville from the pit, so belts from the yard can reach it.
@export var stand_right_of_town: float = 26.0
## The town pole (it carries the village sign): metres past the rim, and
## its height above the snow. The bear walks from the stand to its foot.
@export var village_pole_past_rim: float = 1.5
@export var village_pole_height: float = 4.0

@export_group("Models")
## Tripo models (origin at the feet, facing +z). Empty = placeholder shapes.
@export var bear_model: PackedScene
## Scale for the bear model (it is 2.2 m tall; the stand fits 1.75 m).
@export var bear_model_scale: float = 0.8
@export var stand_model: PackedScene
## Scale for the stand model (x, y, z), so the bear fits behind its counter.
@export var stand_model_scale: Vector3 = Vector3.ONE

@export_group("Bear")
## Walking speed (m/s).
@export var walk_speed: float = 1.6
## Seconds the bear spends building one building (blocks appear one by one).
@export var build_seconds: float = 6.0
## Seconds the bear waits at the stand before leaving to build.
@export var leave_delay: float = 1.0
