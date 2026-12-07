class_name SpecimenLook
extends Resource
## Tunable numbers for the cosmetic surface detail every find gets (see
## SpecimenSurface). Edit data/specimen_look.tres. Must NOT contain logic.

## Bumpy noise normal map, applied with triplanar mapping (no UVs needed).
@export var normal_texture: Texture2D
## How strong the bumps are (0 = smooth plastic look).
@export_range(0.0, 4.0) var normal_strength: float = 0.8
## Noise repeats per metre. Higher = finer grain (fur, stone).
@export var detail_scale: float = 6.0
## Greyscale noise multiplied over the colour, so surfaces look worn and
## uneven. How strong it is = how dark its colour ramp goes (white = none).
@export var mottle_texture: Texture2D
