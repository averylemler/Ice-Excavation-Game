class_name BuildPiece
extends Resource
## One kind of thing the team can build around camp (Avery's Building and
## Decor category): a lamppost, a hole cover, a bridge or a piece of decor.
## Lives in data/building/building_config.tres. Must NOT contain logic.

enum Kind { LAMP, COVER, BRIDGE, DECOR }

@export var id: StringName = &""
@export var title: String = ""
## One line on its build menu card.
@export var blurb: String = ""
## Shop upgrade that unlocks building it.
@export var upgrade: StringName = &""
@export var kind: Kind = Kind.DECOR
## Model to build (a PropKit id, e.g. &"pine").
@export var prop: StringName = &""
## How many the team may build before upgrades (lamps and bridges add with
## stats lamp_count / bridge_count).
@export var base_count: int = 12
## Litres of ice from your pack that build it.
@export var build_litres: float = 10.0
## Radius (m) of its solid footprint, and its height (decor and lamps).
@export var footprint: float = 0.4
@export var height: float = 1.6
## At night, machines this close (m, across the ground) keep working. 0 = no light.
@export var light_radius: float = 0.0
