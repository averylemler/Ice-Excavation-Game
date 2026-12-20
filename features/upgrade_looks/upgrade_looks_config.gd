class_name UpgradeLooksConfig
extends Resource
## Every visible upgrade prop (UpgradeLook), in one list so adding a look is
## one entry. Edit data/upgrade_looks/upgrade_looks.tres. Must NOT contain logic.

@export var looks: Array[UpgradeLook] = []
