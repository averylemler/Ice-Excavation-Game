class_name IceConfig
extends Resource
## Tunable settings for how ice is stored and rebuilt. Edit data/ice_config.tres.

## Size of one grid cell in metres. Smaller = finer chips but slower.
@export var cell_size: float = 0.04
## Cells of air around the block so the outer faces mesh correctly.
@export var padding_cells: int = 2
## Cells per chunk edge. Only chunks touched by a carve are rebuilt.
@export var chunk_cells: int = 8
## Max finished chunk meshes swapped in per frame (keeps frames smooth).
@export var max_chunk_applies_per_frame: int = 12
