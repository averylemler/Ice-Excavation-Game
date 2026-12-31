class_name EnvironmentLayout
extends Resource
## Where every piece of a set stands (land around a pit, a town's extras, a
## lost city). Written by the art scripts, editable by hand. `pieces[i]` is a
## file name in assets/environments/ ("scenery/amber_dune", "kit/fountain",
## "village/igloo" for a Bearville building) and `at[i]` is its place.
## Must NOT contain logic.

@export var pieces: PackedStringArray = PackedStringArray()
@export var at: Array[Transform3D] = []
## Where lights stand (metres) when the place is lit.
@export var lamps: PackedVector3Array = PackedVector3Array()
