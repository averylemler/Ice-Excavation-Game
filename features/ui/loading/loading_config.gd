class_name LoadingConfig
extends Resource
## Tunable numbers and text for the loading screen shown while a pit is made
## or loaded. Edit data/ui/loading_config.tres. Must NOT contain logic.

## Longest the screen waits for the ice to finish meshing after the build (s).
## Far-away chunks may still be meshing when it closes; the game copes.
@export var max_wait_seconds: float = 6.0
## The screen closes once this many chunks are meshed (nearest the camp go
## first), or all of them if fewer; the rest keep meshing in the background.
@export var ready_chunks: int = 400
## Fade-out time when the pit is ready (s).
@export var fade_seconds: float = 0.4
## Background colour of the screen.
@export var background: Color = Color(0.05, 0.09, 0.14, 1.0)
## Colour of the progress bar fill.
@export var bar_color: Color = Color(0.55, 0.85, 1.0, 1.0)
## One of these is shown at random under the progress bar.
@export var tips: PackedStringArray = PackedStringArray()
