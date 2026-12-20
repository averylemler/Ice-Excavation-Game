class_name UpgradeDefinition
extends Resource
## Static data for one purchasable upgrade. One .tres per upgrade in data/upgrades/.
## Read-only at runtime. Must NOT contain logic.

@export var id: StringName = &""
@export var display_name: String = ""
@export_multiline var description: String = ""
@export var cost: int = 0
## Upgrade id that must be owned first (empty = none).
@export var requires: StringName = &""
@export var modifiers: Array[StatModifier] = []
## Tool id this upgrade gives the team (empty = none). Tool upgrades are the
## tool ladder in the shop: toothpick (free) -> spoon -> chisel -> ...
@export var unlocks_tool: StringName = &""
## Only found in caves (CaveService gives it), never sold in the shop.
@export var hidden: bool = false
## Can only be bought once the team has dug this deep in the pit (m, a depth
## milestone, MilestoneService). 0 = any time.
@export var min_depth: float = 0.0
## Tech tree category (a TechCategory id in data/tech_tree/tech_tree_config.tres).
@export var category: StringName = &""
## Path inside the category (one of TechCategory.branches, e.g. "Bears"); empty = the main path.
@export var branch: String = ""
