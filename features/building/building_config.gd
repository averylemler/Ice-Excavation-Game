class_name BuildingConfig
extends Resource
## Numbers for building around camp: the pieces, how far you can reach,
## light, hole covers and bridges. Edit data/building/building_config.tres.
## Must NOT contain logic.

## Everything that can be built, in build menu order (decor last).
@export var pieces: Array[BuildPiece] = []
## How far you can place a piece from your eyes (m).
@export var reach: float = 7.0

@export_group("Light at night")
## Brightness and colour of a lamppost's light, and how far it shines (m).
@export var lamp_energy: float = 2.4
@export var lamp_range: float = 11.0
@export var lamp_color: Color = Color(1.0, 0.78, 0.48)
## The camp lanterns (DayNightConfig.lantern_spots) keep machines this close working (m).
@export var lantern_work_radius: float = 7.0

@export_group("Hole covers")
## Width of a square cover (m).
@export var cover_size: float = 2.4
## A cover only goes over a hole at least this deep under its edges (m).
@export var cover_min_drop: float = 0.8

@export_group("Bridges")
## Walkway width (m) and the most a bridge may span (m).
@export var bridge_width: float = 1.6
@export var bridge_max_length: float = 40.0
## How far past the rim the bridge reaches onto the snow (m).
@export var bridge_overlap: float = 0.8
