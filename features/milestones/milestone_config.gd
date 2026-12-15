class_name MilestoneConfig
extends Resource
## Pit depth milestones (Avery): reaching each depth is celebrated and unlocks
## the upgrades whose `min_depth` it meets. Edit data/milestones/milestone_config.tres.
## Must NOT contain logic.

## Depth (m below the original surface) of each milestone, shallowest first.
@export var depths: PackedFloat32Array = PackedFloat32Array([3.0, 7.0, 12.0, 25.0, 33.0])
## What each milestone is called, and what it unlocks (shown when it is reached).
@export var titles: PackedStringArray = PackedStringArray()
@export var unlocks: PackedStringArray = PackedStringArray()
## The depth reached is sent to the other PCs when it grows by this much (m), or at a milestone.
@export var sync_step: float = 0.5
