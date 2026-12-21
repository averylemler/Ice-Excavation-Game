class_name ToolRackConfig
extends Resource
## Tunable numbers for the tool rack (Avery 2026-12-20: take tools off the
## hotbar and delete them, store them on a tool rack, or sell them back to
## the tool shop). Edit data/tool_rack/tool_rack_config.tres.
## Must NOT contain logic.

const PATH: String = "res://data/tool_rack/tool_rack_config.tres"

## A tool sold back to the shop pays this share of its shop price.
@export_range(0.0, 1.0) var sell_back_ratio: float = 0.5

@export_group("Rack")
## Where the rack stands, from the tool shop table's centre (shop space, m).
## It is a child of the table, so it moves with the shop.
@export var offset_from_shop: Vector3 = Vector3(1.55, -0.45, 0.1)
## Turn of the rack around its post (degrees, 0 = facing the same way as the shop).
@export var degrees: float = -20.0
## Width and height of the rack's back board (m).
@export var board_size: Vector2 = Vector2(1.5, 1.0)
## Height of the board's bottom edge above the deck (m).
@export var board_height: float = 0.55
## Gap between hung tools (m) and how many hang in one row.
@export var peg_spacing: float = 0.22
@export var pegs_per_row: int = 6
## Hung tool models are drawn this many times their first-person size.
@export var model_scale: float = 1.4
## Colours of the rack's frame and back board.
@export var frame_color: Color = Color(0.45, 0.3, 0.17)
@export var board_color: Color = Color(0.72, 0.58, 0.4)
