class_name MuseumTint
extends Resource
## The colour of the museum's ice at one expedition site (Avery: blue, then
## green, yellow / orange, red and pink, matching the ice of the place).
## Read-only data in data/museum/tints/; MuseumConfig.tints lists them in the
## order of the expeditions.

## For the debug panel.
@export var display_name: String = ""

@export_group("Kinds of ice")
## Walls; ribs, columns and floor; dark mouldings; the plaques text is on.
## Straight shader values, brighter on screen than they look here.
@export var wall: Color = Color(0.42, 0.67, 0.88)
@export var trim: Color = Color(0.80, 0.92, 1.0)
@export var dark: Color = Color(0.10, 0.34, 0.62)
@export var plaque: Color = Color(0.03, 0.10, 0.20)

@export_group("In the ice")
## Frost on it, its depths, and the depths of the chandelier's crystals.
@export var frost: Color = Color(0.93, 0.97, 1.0)
@export var depth: Color = Color(0.09, 0.33, 0.6)
@export var crystal_depth: Color = Color(0.3, 0.6, 0.85)
## How white the joints between the ice blocks are. Strong white joints make
## warm colours look like brick.
@export_range(0.0, 1.0) var joints: float = 0.55

@export_group("Light and signs")
## Clear ice in the windows, lamplight, and the sign boards.
@export var pane: Color = Color(0.72, 0.88, 1.0)
@export var lamp: Color = Color(0.86, 0.93, 1.0)
@export var sign_board: Color = Color(0.07, 0.2, 0.36)


## Colours the museum's shared materials with this tint.
func paint(config: MuseumConfig) -> void:
	for ice: ShaderMaterial in [config.ice_material, config.crystal_material]:
		ice.set_shader_parameter(&"wall_color", wall)
		ice.set_shader_parameter(&"trim_color", trim)
		ice.set_shader_parameter(&"dark_color", dark)
		ice.set_shader_parameter(&"plaque_color", plaque)
		ice.set_shader_parameter(&"frost_color", frost)
		ice.set_shader_parameter(&"joint_frost", joints)
	config.ice_material.set_shader_parameter(&"deep_color", depth)
	config.crystal_material.set_shader_parameter(&"deep_color", crystal_depth)
	config.pane_material.set_shader_parameter(&"day_color", pane)
	config.sign_material.albedo_color = sign_board
