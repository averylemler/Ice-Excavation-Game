class_name BearLook
extends Resource
## Numbers for how the bears look: fur and the colours of their clothes.
## Edit data/village/bear_look.tres.

## Longest fur (m, on a bear as big as the trader).
@export var fur_length: float = 0.05
## Layers of fur for each GraphicsPreset.fur_detail: close by, and further away.
@export var near_layers: PackedInt32Array = PackedInt32Array([0, 8, 16])
@export var far_layers: PackedInt32Array = PackedInt32Array([0, 4, 6])
## Up to this far away (m) a bear has all its layers, and up to this far any.
@export var near_metres: float = 9.0
@export var far_metres: float = 28.0
## Colours that tint the fur; each bear gets one.
@export var fur_tones: Array[Color] = [Color.WHITE]
@export var scarf_colors: Array[Color] = [Color(0.8, 0.1, 0.1)]
@export var smock_color: Color = Color(0.9, 0.86, 0.76)
@export var beret_color: Color = Color(0.6, 0.08, 0.13)
## A bear this close to a player (m) looks at them now and then.
@export var notice_metres: float = 6.0
