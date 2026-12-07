class_name PitLayer
extends Resource
## One depth layer of the open pit (top to bottom in PitConfig.layers).
## Deeper layers are harder (need a better tool), worth more, and hold rarer,
## bigger finds. Read-only data. Must NOT contain logic.

@export var display_name: String = ""
## Thickness in metres.
@export var thickness: float = 3.0
## Lowest tool tier that can cut this ice (data/tools/*.tres `tier`). Weaker
## tools bounce off, except right around a find (PitConfig.find_soft_margin).
@export var min_tool_tier: int = 1
## Selling price multiplier for ice cut from this layer.
@export var value_multiplier: float = 1.0
## Shader tint, 0 = clear top ice .. 1 = deepest blue.
@export_range(0.0, 1.0) var shade: float = 0.0
## How many finds are buried in this layer in each new pit.
@export var find_count: int = 2
## The finds this layer can hold; each new pit picks find_count of them at random.
@export var find_pool: Array[SpecimenDefinition] = []
