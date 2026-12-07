class_name ColdCaseDefinition
extends Resource
## Static data for one cold case: a short story and the finds that solve it.
## One .tres per case in data/cold_cases/. Must NOT contain logic.

@export var id: StringName = &""
@export var title: String = ""
## One or two sentences shown in the Cases tab.
@export_multiline var story: String = ""
## SpecimenDefinition ids of the finds that close the case (about 5).
@export var find_ids: Array[StringName] = []
## Dollars paid to the team when the case is closed.
@export var reward: int = 0
