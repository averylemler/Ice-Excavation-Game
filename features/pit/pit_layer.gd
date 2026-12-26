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
## How hard this ice is to dig: every tool clears 1/hardness as much of it per
## swing (smaller chips), and saws cut it that many times slower. 1 = the top
## snow. Bears and robots have their own (hardness_exponent in their config).
@export_range(1.0, 100.0) var hardness: float = 1.0
## Selling price multiplier for ice cut from this layer.
@export var value_multiplier: float = 1.0
## Shader tint, 0 = clear top ice .. 1 = deepest blue.
@export_range(0.0, 1.0) var shade: float = 0.0
## How many finds are buried in this layer in each new pit, when
## find_spacing is 0.
@export var find_count: int = 2
## About one find per find_spacing x find_spacing metres of pit area (Avery:
## "one item every 8 m" near the top, sparser deeper), so bigger pits get more.
## 0 = use find_count.
@export var find_spacing: float = 0.0
## The finds this layer can hold. Each new pit picks from it at random; a kind
## can appear more than once when the layer needs more finds than the pool has.
@export var find_pool: Array[SpecimenDefinition] = []
