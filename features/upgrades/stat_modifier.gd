class_name StatModifier
extends Resource
## One change to one stat, e.g. "brush_radius x1.4". Part of an UpgradeDefinition.
## Final value = (base + add) * multiply. See stat_block.gd.

@export var stat: StringName = &""
@export var add: float = 0.0
@export var multiply: float = 1.0
