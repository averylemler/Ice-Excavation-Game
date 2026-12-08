class_name SettingsConfig
extends Resource
## Defaults and ranges for the player's settings. Edit data/settings/settings_config.tres.

## Graphics levels, lowest first.
@export var presets: Array[GraphicsPreset] = []
## Graphics level picked on first start (index into presets).
@export var default_quality: int = 1
## Master volume (0..1) on first start.
@export var default_volume: float = 0.8
## Mouse sensitivity multiplier range (1 = PlayerConfig.mouse_sensitivity).
@export var sensitivity_range: Vector2 = Vector2(0.25, 3.0)
