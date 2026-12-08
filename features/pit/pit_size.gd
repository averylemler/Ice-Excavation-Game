class_name PitSize
extends Resource
## One pit size players can pick for a new pit (Small, Standard, Large).
## Read-only data in data/pit/pit_config.tres (`sizes`). Must NOT contain logic.

@export var display_name: String = "Standard"
## One line for the size buttons.
@export var blurb: String = ""
## Grid width and length (m); the camp sits in the middle.
@export var size_xz: Vector2 = Vector2(40.0, 40.0)
## Widest rim radius (m), see PitOutline.
@export var outline_radius: float = 19.4
