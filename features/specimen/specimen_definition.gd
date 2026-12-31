class_name SpecimenDefinition
extends Resource
## Static data for one frozen specimen (and the ice block it comes in).
## One .tres per specimen in data/specimens/. Must NOT contain logic.

@export var id: StringName = &""
@export var display_name: String = ""
## Shown in the compendium once found.
@export_multiline var description: String = ""
## Compendium group, e.g. "Animal", "Artifact", "Space debris", "Myth".
@export var category: String = "Animal"
## The placeholder or real model scene. Its root must use specimen.gd.
@export var scene: PackedScene
## True for the giant final finds (one per map, at the very bottom of the pit).
## Final finds are never put in a layer's find_pool; PitConfig.final_finds lists them.
@export var is_final: bool = false
## Id of an older find this one took the place of, so saved games keep it.
@export var replaces: StringName = &""
@export_group("Ice block")
## Size of the ice block in metres.
@export var block_size: Vector3 = Vector3(1.5, 1.5, 1.5)
## Ice grid cell size in metres for this block (0 = data/ice_config.tres).
## Big blocks use bigger cells so carving and meshing stay fast.
@export var cell_size: float = 0.0
## Where the specimen sits inside the block, as a fraction of block_size.
@export var position_in_block: Vector3 = Vector3(0.5, 0.45, 0.5)
## Ice from this block sells for this many times the base price per litre.
@export var ice_price_multiplier: float = 1.0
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
