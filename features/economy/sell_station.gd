class_name SellStation
extends Interactable
## The sell crate. Pressing E on it asks EconomyService to sell your pack.
## Must NOT change money itself.


func _ready() -> void:
	super._ready()
	interacted.connect(_on_interacted)


func _on_interacted() -> void:
	GameSession.economy.request_sell()
