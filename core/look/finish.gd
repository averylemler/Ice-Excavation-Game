class_name Finish
## What the parts of a tool or machine can be made of: colour, metallic,
## roughness, glow and wood grain, by name. MeshForge writes these into the
## model, and worn_look.gdshader draws them. No game logic.

## Finishes that don't chip to bare metal on their edges.
const SOFT: Array[StringName] = [&"rubber", &"felt", &"plastic", &"glass", &"copper", &"brass", &"tin"]

## name -> [colour, metallic, roughness, glow, wood grain]
const ALL: Dictionary[StringName, Array] = {
	&"steel": [Color(0.72, 0.74, 0.78), 0.9, 0.3, 0.0, 0.0],
	&"tin": [Color(0.74, 0.77, 0.81), 0.55, 0.42, 0.0, 0.0],
	&"dark_steel": [Color(0.36, 0.38, 0.42), 0.85, 0.4, 0.0, 0.0],
	&"iron": [Color(0.24, 0.25, 0.28), 0.7, 0.55, 0.0, 0.0],
	&"copper": [Color(0.85, 0.5, 0.32), 0.9, 0.32, 0.0, 0.0],
	&"brass": [Color(0.87, 0.68, 0.32), 0.9, 0.3, 0.0, 0.0],
	&"rubber": [Color(0.11, 0.11, 0.12), 0.0, 0.85, 0.0, 0.0],
	&"plastic": [Color(0.19, 0.2, 0.22), 0.0, 0.5, 0.0, 0.0],
	&"wood": [Color(0.62, 0.41, 0.22), 0.0, 0.6, 0.0, 1.0],
	&"pale_wood": [Color(0.88, 0.75, 0.52), 0.0, 0.75, 0.0, 1.0],
	&"felt": [Color(0.95, 0.9, 0.78), 0.0, 1.0, 0.0, 0.0],
	&"white": [Color(0.9, 0.92, 0.94), 0.0, 0.35, 0.0, 0.0],
	&"yellow": [Color(0.95, 0.68, 0.08), 0.0, 0.4, 0.0, 0.0],
	&"orange": [Color(0.93, 0.42, 0.06), 0.0, 0.4, 0.0, 0.0],
	&"red": [Color(0.78, 0.13, 0.08), 0.0, 0.4, 0.0, 0.0],
	&"pink": [Color(0.93, 0.42, 0.6), 0.0, 0.35, 0.0, 0.0],
	&"purple": [Color(0.44, 0.24, 0.68), 0.0, 0.4, 0.0, 0.0],
	&"blue": [Color(0.12, 0.38, 0.75), 0.0, 0.4, 0.0, 0.0],
	&"teal": [Color(0.05, 0.5, 0.56), 0.0, 0.4, 0.0, 0.0],
	&"green": [Color(0.1, 0.48, 0.25), 0.0, 0.4, 0.0, 0.0],
	&"glass": [Color(0.08, 0.13, 0.18), 0.3, 0.06, 0.0, 0.0],
	&"dial": [Color(0.96, 0.95, 0.9), 0.0, 0.3, 0.0, 0.0],
	&"warm_glow": [Color(1.0, 0.82, 0.42), 0.0, 0.4, 3.0, 0.0],
	&"hot_glow": [Color(1.0, 0.42, 0.1), 0.0, 0.4, 3.0, 0.0],
	&"red_glow": [Color(1.0, 0.16, 0.18), 0.0, 0.4, 3.0, 0.0],
	&"cyan_glow": [Color(0.3, 0.88, 1.0), 0.0, 0.4, 2.5, 0.0],
	&"green_glow": [Color(0.5, 1.0, 0.3), 0.0, 0.4, 1.6, 0.0],
	&"flame": [Color(0.3, 0.6, 1.0), 0.0, 0.4, 3.5, 0.0],
}
