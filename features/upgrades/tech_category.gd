class_name TechCategory
extends Resource
## One category (column of the sidebar) of the tech tree: Tools, Pack,
## Skills, Automation, ... Lives inside data/tech_tree/tech_tree_config.tres.
## Upgrades join a category with UpgradeDefinition.category = id.
## Must NOT contain logic.

@export var id: StringName = &""
@export var display_name: String = ""
## One line under the category name in the tree.
@export var blurb: String = ""
## Accent colour of the category's button and lines.
@export var color: Color = Color(0.4, 0.7, 1.0)
## Named paths inside the category, top to bottom (Automation: "Bears",
## "Robots"). Upgrades pick one with UpgradeDefinition.branch. Empty = one path.
@export var branches: PackedStringArray = PackedStringArray()
