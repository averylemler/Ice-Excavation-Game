class_name TechTreeConfig
extends Resource
## The tech tree's categories, in sidebar order, and the sizes of its cards
## (Avery: upgrades as a tech tree, not a list). Edit
## data/tech_tree/tech_tree_config.tres. Must NOT contain logic.

@export var categories: Array[TechCategory] = []

@export_group("Cards")
## Size of one upgrade card (px).
@export var card_size: Vector2 = Vector2(176, 74)
## Space between card columns and between rows (px).
@export var column_gap: float = 46.0
@export var row_gap: float = 16.0
## Height of a path's name above its cards ("Bears", "Robots").
@export var header_height: float = 34.0
## Width of the lines between cards.
@export var line_width: float = 3.0

@export_group("Card colours")
## Owned upgrades.
@export var owned_fill: Color = Color(0.16, 0.36, 0.24, 0.95)
## Can be bought now (enough money).
@export var ready_fill: Color = Color(0.13, 0.27, 0.45, 0.97)
## Can be bought once you have the money.
@export var short_fill: Color = Color(0.1, 0.18, 0.29, 0.95)
## Needs another upgrade first, or a deeper dig.
@export var locked_fill: Color = Color(0.1, 0.12, 0.16, 0.92)
## Lines between cards that are not owned yet.
@export var locked_line: Color = Color(0.45, 0.5, 0.58, 0.45)
