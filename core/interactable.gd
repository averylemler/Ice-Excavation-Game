class_name Interactable
extends StaticBody3D
## Something the player can look at and press E on (sell crate, shop table...).
## Shared by several features, so it lives in core/. It only shows a prompt and
## emits `interacted`; the owner of the object decides what that does.

## Emitted on the PC of the player who pressed interact.
signal interacted()

## Text shown in the HUD, e.g. "Press E to sell ice".
@export var prompt: String = "Press E"


func _ready() -> void:
	collision_layer = PhysicsLayers.INTERACTABLE | PhysicsLayers.WORLD
	collision_mask = 0


## Called by the player's Interactor when interact is pressed while aiming here.
func interact() -> void:
	interacted.emit()
