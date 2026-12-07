class_name CollectionConfig
extends Resource
## Tunable numbers for the find collection and its board at camp.
## Edit data/collection/collection_config.tres. Must NOT contain logic.

## Folder with every SpecimenDefinition (the board has a slot for each).
@export_dir var definitions_folder: String = "res://data/specimens"
## Where the board stands on the camp deck (x, z from the deck's centre) and
## which way it faces (degrees around Y; 0 = facing +Z).
@export var board_on_deck: Vector2 = Vector2(-2.2, -2.75)
@export var board_facing_degrees: float = 0.0
## Slots per row on the board, and the size of one slot (m).
@export var columns: int = 4
@export var slot_size: float = 0.5
## Height of the board's bottom edge above the deck (m).
@export var board_bottom: float = 0.5
@export_group("Flight")
## A freed find rises this high (m) out of the ice, then flies to its slot.
@export var rise_height: float = 1.5
@export var rise_seconds: float = 0.8
@export var fly_seconds: float = 1.6
## Spins this many turns on the way.
@export var spin_turns: float = 1.0
