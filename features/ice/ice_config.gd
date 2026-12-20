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
@export var max_chunk_applies_per_frame: int = 8
## Stop swapping meshes in once this many milliseconds were spent in a frame.
@export var max_apply_ms_per_frame: float = 3.0
## Smallest chip radius, in cells. Tiny tools (toothpick) are raised to this
## on blocks with big cells, because smaller chips would not show.
@export var min_chip_radius_cells: float = 0.75
## How much each chip rounds off the edges where it meets ice already dug,
## as a share of the chip radius (0 = sharp ridges and spikes between chips,
## the old look). Capped at 3 cells by the ice grid. See DECISIONS "Smooth digging".
@export_range(0.0, 2.0) var carve_blend_ratio: float = 1.0
## After each chip, this many passes wear down thin fins and spikes of ice
## sticking out around it (0 = off). Each pass costs a little carve time.
@export_range(0, 4) var carve_smooth_passes: int = 2
@export_group("Loose pieces")
## Free-floating pieces up to this size are collected into the pack
## automatically. Bigger free pieces stay (to be broken up by the player).
@export var loose_piece_max_litres: float = 3.0
## How far around each chip (in cells) to look for pieces it broke free.
@export var loose_search_margin_cells: int = 3
