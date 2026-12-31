class_name HearthstarConfig
extends Resource
## Tunable numbers and names for the Hearthstar (Avery): a star broken into
## five pieces, one hidden in each environment's lost city. The pieces come
## together on a stand in the owl's museum, and the whole star lights up.
## Edit data/hearthstar/hearthstar_config.tres. Read-only at runtime.

@export_group("Pieces")
## One per expedition, in order, clockwise from the top: colour and name.
@export var colors: PackedColorArray = PackedColorArray()
@export var names: PackedStringArray = PackedStringArray()

@export_group("Star")
## From the middle to a point of the star, to the notches between the points,
## and half its thickness in the middle (m).
@export var radius: float = 2.0
@export var notch_radius: float = 0.85
@export var depth: float = 0.32
## Height of the star's middle over the museum floor (m).
@export var height: float = 3.75
## Gap (m) between two pieces.
@export var gap: float = 0.03

@export_group("Light")
## How strongly pieces glow while some are missing, and once the star is whole.
@export var piece_glow: float = 0.35
@export var whole_glow: float = 1.1
## Brightness and reach (m) of the light of the whole star. A star with n of 5
## pieces shines with a small share of it.
@export var light_energy: float = 5.0
@export var light_reach: float = 18.0
@export var light_color: Color = Color(1.0, 0.86, 0.6)
@export var share_when_broken: float = 0.12
## Turns per minute of the rays round the whole star.
@export var ray_turns_per_minute: float = 0.7

@export_group("A new piece")
## A new piece floats this far down into its place, and takes this long (s).
@export var drop: float = 2.2
@export var drop_seconds: float = 2.4
## Seconds the whole star takes to light up.
@export var light_up_seconds: float = 3.5

@export_group("Words")
## The plaque, and what the owl says. %d = pieces found.
@export var title: String = "THE HEARTHSTAR"
@export_multiline var plaque_none: String = ""
@export_multiline var plaque_some: String = ""
@export_multiline var plaque_whole: String = ""
@export var owl_piece: String = ""
@export var owl_whole: String = ""


## How many pieces make the star whole.
func count() -> int:
	return colors.size()
