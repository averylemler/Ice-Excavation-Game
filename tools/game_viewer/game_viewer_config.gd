class_name GameViewerConfig
extends Resource
## Where the game viewer page (tools/game_viewer.gd) draws the line between
## "fine" and "worth a look". Edit data/game_viewer/game_viewer_config.tres.
## Dev tool only: the game never loads it. Must NOT contain logic.

const PATH: String = "res://data/game_viewer/game_viewer_config.tres"

@export_group("Prices")
## An upgrade locked to a depth is flagged when its price belongs this many
## ice layers deeper (or shallower) than the layer that unlocks it.
@export var layers_out_of_step: int = 2
## A digging tool is flagged when it takes more full packs of ice to pay for than this.
@export var max_tool_packs: float = 20.0
## An upgrade is flagged when it costs more than this many times the upgrade before it.
@export var max_price_jump: float = 15.0
@export_group("Finds")
## A find is flagged when it pays this many times more, or less, than the
## middle find of the first layer it is buried in.
@export var find_pay_factor: float = 10.0
@export_group("Depths")
## A milestone counts as "at" a layer or an upgrade's lock within this many metres.
@export var depth_match: float = 0.15
@export_group("Pictures")
## Edge (px) of one find or icon in the page's picture sheets, and finds per row.
@export var picture_size: int = 176
@export var icon_size: int = 80
@export var sheet_columns: int = 8
