class_name MuseumConfig
extends Resource
## Tunable numbers for the owl curator's museum around the find board.
## Edit data/museum/museum_config.tres. Read-only at runtime.

## Space (m) between the board and the walls, and in front of it to the columns.
@export var side_margin: float = 0.7
@export var front_depth: float = 1.8
## Space (m) above the board up to the ceiling.
@export var head_room: float = 0.6
## Where the owl's perch stands, from the board's front right corner (x, z).
@export var owl_from_corner: Vector2 = Vector2(0.15, 0.9)
## Tripo model of the owl (origin at its feet, facing +z). Empty = shapes.
@export var owl_model: PackedScene
## What the owl says when it buys a freed find. %s = find name, %s = price.
@export var buy_lines: PackedStringArray = PackedStringArray()
## What the owl says to visitors now and then.
@export var idle_lines: PackedStringArray = PackedStringArray()
## Seconds a speech bubble stays up, and between idle remarks.
@export var speech_seconds: float = 6.0
@export var idle_every_seconds: float = 45.0
