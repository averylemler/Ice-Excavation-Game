class_name ScannerConfig
extends Resource
## Tunable numbers for the find scanner. Edit data/scanner/scanner_config.tres.
## Must NOT contain logic.

## Shop upgrades that unlock each scanner level, lowest first (data/upgrades/pit/).
@export var upgrades: Array[StringName] = [&"scanner_1", &"scanner_2", &"scanner_3"]
## How far (m) each scanner level sees, same order as upgrades.
@export var ranges: PackedFloat32Array = PackedFloat32Array([8.0, 16.0, 80.0])
## How long finds stay highlighted after a scan (s).
@export var glow_seconds: float = 5.0
## Wait between scans (s).
@export var cooldown_seconds: float = 6.0
## Highlight colour (seen through the ice).
@export var glow_color: Color = Color(0.3, 1.0, 0.85)
