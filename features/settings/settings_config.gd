class_name SettingsConfig
extends Resource
## Defaults and ranges for the player's settings. Edit data/settings/settings_config.tres.

## Graphics levels, lowest first.
@export var presets: Array[GraphicsPreset] = []
## Graphics level picked on first start (index into presets).
@export var default_quality: int = 1
## Master volume (0..1) on first start.
@export var default_volume: float = 0.8
## Volume of digging, machines, bears and menus (0..1) on first start.
@export var default_effects_volume: float = 1.0
## Volume of the wind and the pit's air (0..1) on first start.
@export var default_ambience_volume: float = 0.8
## Mouse sensitivity multiplier range (1 = PlayerConfig.mouse_sensitivity).
@export var sensitivity_range: Vector2 = Vector2(0.25, 3.0)
## Control tips (bottom left corner) shown on first start.
@export var default_control_tips: bool = true
## Next goal (top left) and first-time hints (top right) shown on first start.
@export var default_next_goal: bool = true
@export var default_first_hints: bool = true

@export_group("Ice weight")
## Unit for ice weights on first start: 0 = pounds, 1 = kilograms (Avery).
@export var default_weight_unit: int = 0
## Kilograms one litre of ice weighs (the game measures ice in litres inside).
@export var ice_kg_per_litre: float = 0.917
## Pounds in one kilogram.
@export var lbs_per_kg: float = 2.20462
