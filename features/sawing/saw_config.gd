class_name SawConfig
extends Resource
## Tunable numbers for saw lines and ice blocks (Avery 2026-12-19): how a
## drawn line becomes a groove, how far to look for blocks it set free, how
## thin scraps are swept up, and what sawn blocks sell for.
## How deep and fast each saw cuts is on its tool (ToolDefinition.saw_depth,
## saw_speed). Edit data/sawing/saw_config.tres. Must NOT contain logic.

@export_group("Drawing")
## A new point is added to the drawn line every this many metres.
@export var point_spacing: float = 0.04
## Lines shorter than this (m) are not cut (a click instead of a drag).
@export var min_line_length: float = 0.12
## Longest line one cut can be (m). Drawing stops there.
@export var max_line_length: float = 3.0
## Bends smaller than this (m) are straightened before cutting (fewer grooves).
@export var simplify_tolerance: float = 0.02
## Points of a line more than this (m) below the surface it was drawn on
## (they dipped into an older groove) are lifted back up to it (B-042).
@export var dip_tolerance: float = 0.05
## A line into the pit that ends this close (m) to an older groove or a
## hole is stretched to meet it, so the cell it was meant to close comes out.
@export var end_snap: float = 0.15
## Width of the drawn line on the ice (m) and its colours.
@export var line_width: float = 0.018
@export var line_color: Color = Color(1.0, 0.45, 0.2)
@export var cut_color: Color = Color(0.25, 0.3, 0.4)

@export_group("Groove")
## Groove width in grid cells. Must be over 1 so a groove always separates
## the ice on its two sides (pit cells are 6 cm: 1.5 = 9 cm).
@export var kerf_cells: float = 1.5
## The groove starts this far above the drawn line (m), so it opens cleanly.
@export var lift: float = 0.1
## Seconds between saw stroke animations while a line is being cut.
@export var stroke_seconds: float = 0.22

@export_group("Blocks")
## How far (m) to the sides of a cut to look for a block it set free.
## Blocks wider than about this are not found.
@export var search_margin: float = 1.2
## Freed pieces up to this size go straight into the pack (crumbs).
@export var crumb_max_litres: float = 3.0
## Scraps of ice at most this many grid cells thick, left between a cut and
## an older cut, are swept into the pack with the crumbs (0 = off). 2 = 12 cm.
@export var sliver_cells: int = 2
## Pieces bigger than this stay part of the pit.
@export var max_block_litres: float = 1500.0
## Clean sawn blocks sell for this many times the same ice chipped out.
@export var block_value_multiplier: float = 1.25
## A freed block drops at most this many grid cells onto what is below it.
@export var max_drop_cells: int = 80
## Most blocks lying around at once (oldest small ones are not removed:
## new cuts simply stop freeing blocks past this).
@export var max_blocks: int = 150
