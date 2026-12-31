class_name GraphicsPreset
extends Resource
## One graphics quality level (Low, Medium, High). Edit data/settings/settings_config.tres.

@export var display_name: String = "High"
## 3D render resolution as a share of the window (FSR upscales the rest).
@export_range(0.5, 1.0) var render_scale: float = 1.0
## MSAA for 3D: 0 off, 1 = 2x, 2 = 4x (Viewport.MSAA_*).
@export_range(0, 2) var msaa: int = 1
@export var shadows: bool = true
## Sun shadow distance (m); shorter = sharper and cheaper.
@export var shadow_distance: float = 60.0
@export var ssao: bool = true
@export var glow: bool = true
## Ice shader detail (ice.gdshader `detail`): 2 full, 1 lighter, 0 lightest.
@export_range(0, 2) var ice_detail: int = 2
## Layers of fur on the bears (BearLook near_layers / far_layers): 2 all, 1 half, 0 none.
@export_range(0, 2) var fur_detail: int = 2
