class_name CaveConfig
extends Resource
## Tunable numbers for the hidden caves in the pit ice. Edit
## data/caves/cave_config.tres. Read-only at runtime.

@export_group("Placement")
## Caves start in this layer (0 = Fresh Snowpack). Deeper layers get caves too.
@export var first_layer: int = 1
## About one cave per cave_spacing x cave_spacing m of pit per layer (at least one).
@export var cave_spacing: float = 24.0
## Clear space (m) between a cave and finds, mounds, the camp and other caves.
@export var gap: float = 1.0
## Tries per cave to find a free spot before giving up on it.
@export var placement_tries: int = 60

@export_group("Shape")
## Each cave is a chain of overlapping round rooms: how many (min, max).
@export var room_count: Vector2i = Vector2i(3, 5)
## Radius (m) of each round room (min, max).
@export var room_radius: Vector2 = Vector2(1.3, 1.9)
## The next room's centre is this share of the last room's radius away.
@export var room_step: float = 0.9
## The flat floor sits this share of the first room's radius below its centre.
@export var floor_depth: float = 0.6

@export_group("Chest")
## Money in a chest once every hidden upgrade is found, times the layer's value.
@export var money_reward: int = 300
## Warm light from the chest; it glows through the ice so a cave can be spotted.
@export var light_color: Color = Color(1.0, 0.75, 0.4)
@export var light_energy: float = 1.6
@export var light_range: float = 7.0
