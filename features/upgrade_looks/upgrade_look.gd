class_name UpgradeLook
extends Resource
## One visible change an upgrade makes to the world (Avery: upgrades should
## change how things look, not only the numbers): a PropKit prop that
## appears at a named anchor (the museum, Bearville, the bear's stand, the
## camp) once the team owns the upgrade. Lives in
## data/upgrade_looks/upgrade_looks.tres. Must NOT contain logic.

## The upgrade that shows it.
@export var upgrade: StringName = &""
## Where it goes: an anchor the level registers with UpgradeLooks.add_anchor
## (museum, museum_hall, museum_giant, museum_centre, bearville, bear_stand, camp).
@export var anchor: StringName = &""
## PropKit id of the model.
@export var prop: StringName = &""
## Position (m) and turn (degrees) in the anchor's own space.
@export var offset: Vector3 = Vector3.ZERO
@export var yaw_degrees: float = 0.0
@export var scale: float = 1.0
## Ground it takes up (m from its middle), so town lampposts keep clear of it.
@export var radius: float = 1.2
