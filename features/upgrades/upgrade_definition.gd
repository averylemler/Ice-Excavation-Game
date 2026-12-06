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
