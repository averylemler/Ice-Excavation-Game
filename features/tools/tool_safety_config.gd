class_name ToolSafetyConfig
extends Resource
## Where the tech tree's "Gentle / Careful / Rough on finds" labels switch,
## by a tool's specimen_impact. Edit data/tools_safety.tres. No logic.

const PATH: String = "res://data/tools_safety.tres"

## Impact up to this is "Gentle on finds" (heat tools).
@export var gentle_max_impact: float = 0.5
## Impact up to this is "Careful near finds" (hand tools); above is "Rough".
@export var careful_max_impact: float = 1.25
