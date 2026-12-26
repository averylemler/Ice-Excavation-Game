class_name BalanceRule
extends Resource
## One sentence about how Frostbound should feel, with the numbers that test
## it (data/balance/rules/*.tres). BalanceJudge measures `measure` and compares
## it with low..high: inside = pass, inside warn_low..warn_high = warn, else
## fail. Must NOT contain logic.

@export var id: String = ""
## The rule in plain words.
@export var title: String = ""
## Why, and where it comes from.
@export_multiline var why: String = ""
## "Avery" (Avery said it), "design doc" (a target in docs/), or "proposed"
## until Avery agrees to it.
@export var source: String = "proposed"
## What BalanceJudge measures (a key of its MEASURES).
@export var measure: StringName = &""
## "minutes", "hours", "percent", "times" or "metres".
@export var unit: String = ""
## Per layer: one value per ice layer (NAN = the rule skips that layer).
## Across the game: one value.
@export var low: PackedFloat32Array = PackedFloat32Array()
@export var high: PackedFloat32Array = PackedFloat32Array()
@export var warn_low: PackedFloat32Array = PackedFloat32Array()
@export var warn_high: PackedFloat32Array = PackedFloat32Array()
