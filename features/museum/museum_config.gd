class_name MuseumConfig
extends Resource
## Tunable numbers for the owl curator's walk-in museum (Avery: a building you
## walk into, small finds on tables, bigger ones on podiums, large finds on
## large stands, each with a label; the giant final finds get their own hall).
## Edit data/museum/museum_config.tres. Read-only at runtime.

@export_group("Where")
## Clear snow (m) between the pit rim and the front of the museum. Its
## direction from the camp is the boardwalk's (PitConfig.walkway_degrees).
@export var gap_past_rim: float = 2.5
## Width of the boardwalk from the camp deck to the door (m).
@export var bridge_width: float = 1.6

@export_group("Hall")
## Least inside width and the wall height of the main hall, and the open
## space inside the door (the owl's desk) before the first exhibits (m).
## With many finds the hall gets more lanes (wider) rather than longer than
## max_hall_length.
@export var hall_width: float = 14.0
@export var max_hall_length: float = 40.0
@export var wall_height: float = 4.5
@export var entrance_depth: float = 4.5
## Width and height of the front door (m).
@export var door_size: Vector2 = Vector2(2.6, 3.2)
## A ceiling lamp every this many metres along the hall, and its brightness.
@export var light_every: float = 7.0
@export var light_energy: float = 1.4

@export_group("Exhibits")
## A find is small (on a table) when its ice block's longest side is under
## small_max, and large (on a large stand) from large_min; podiums between.
@export var small_max: float = 1.2
@export var large_min: float = 2.6
## Tables along the side walls: length, depth, top height, finds per table,
## and spacing along the wall (m).
@export var table_size: Vector3 = Vector3(0.8, 0.8, 2.6)
@export var finds_per_table: int = 3
@export var table_pitch: float = 3.4
## Podiums: side, top height, spacing (m).
@export var podium_size: Vector2 = Vector2(0.8, 1.0)
@export var podium_pitch: float = 2.4
## Large stands down the middle: side, height, spacing (m).
@export var large_size: Vector2 = Vector2(3.2, 0.35)
@export var large_pitch: float = 4.6
## Biggest side of a shown model (m) on a table, a podium and a large stand.
@export var small_fit: float = 0.42
@export var podium_fit: float = 0.8
@export var large_fit: float = 2.4

@export_group("Giant finds hall")
## The hall behind the main hall: least inside width, wall height (m).
@export var giant_hall_width: float = 22.0
@export var giant_wall_height: float = 9.0
## Plinths: side, height, spacing (m); two rows this far from the middle.
@export var giant_size: Vector2 = Vector2(6.0, 0.6)
@export var giant_pitch: float = 8.0
@export var giant_row_x: float = 5.0
## Biggest side of a shown giant find (m).
@export var giant_fit: float = 5.0

@export_group("Glass cases")
## Owning this upgrade puts every find under glass (Avery: visible upgrades).
@export var glass_upgrade: StringName = &"display_cases"
## Glass box around a find: this much wider and taller than the find's fit (m).
@export var glass_margin: float = 0.12

@export_group("Owl")
## Where the owl's perch stands inside the door (x from the middle, z in from the front wall).
@export var owl_spot: Vector2 = Vector2(2.6, 2.2)
## Tripo model of the owl (origin at its feet, facing +z). Empty = shapes.
@export var owl_model: PackedScene
## What the owl says when it buys a freed find. %s = find name, %s = price.
@export var buy_lines: PackedStringArray = PackedStringArray()
## What the owl says to visitors now and then.
@export var idle_lines: PackedStringArray = PackedStringArray()
## Seconds a speech bubble stays up, and between idle remarks.
@export var speech_seconds: float = 6.0
@export var idle_every_seconds: float = 45.0

@export_group("Flight")
## A freed find rises this high (m) out of the ice, then flies to its stand.
@export var rise_height: float = 1.5
@export var rise_seconds: float = 0.8
@export var fly_seconds: float = 2.2
## Spins this many turns on the way.
@export var spin_turns: float = 1.0
