class_name CollectionConfig
extends Resource
## Tunable data for the find collection. The museum that shows it has its own
## numbers (data/museum/museum_config.tres).
## Edit data/collection/collection_config.tres. Must NOT contain logic.

## Folder with every SpecimenDefinition (the museum has a stand for each).
@export_dir var definitions_folder: String = "res://data/specimens"
