class_name SpecimenDefinition
extends Resource
## Static data for one frozen specimen (and the ice block it comes in).
## One .tres per specimen in data/specimens/. Must NOT contain logic.

@export var id: StringName = &""
@export var display_name: String = ""
## The placeholder or real model scene. Its root must use specimen.gd.
@export var scene: PackedScene
@export_group("Ice block")
## Size of the ice block in metres.
@export var block_size: Vector3 = Vector3(1.5, 1.5, 1.5)
@export_group("Reward")
## Dollars paid when freed at 100 % condition (scaled by condition).
@export var base_bonus: int = 1500
## Exposure (0..1) at which the specimen counts as freed.
@export_range(0.5, 1.0) var freed_threshold: float = 0.9
@export_group("Damage")
## Condition % lost by a full-depth hit with impact 1.
@export var damage_per_hit: float = 4.0
## Everyone gets a warning when condition drops to or below this %.
@export var low_condition_warning_percent: float = 10.0
@export_group("Exposure sampling")
## How many points on the surface are checked for "is it uncovered?".
@export var sample_point_count: int = 300
## A point counts as exposed when there is air this far out from the surface.
@export var exposure_probe_distance: float = 0.03
