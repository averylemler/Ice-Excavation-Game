class_name SoundDefinition
extends Resource
## One sound the game can play: its recordings (one is picked at random each
## time), how loud it is and how far away it can be heard. One .tres per sound
## in data/audio/sounds/. Must NOT contain logic.

## Which volume slider the sound follows (the audio bus it plays on).
enum Channel { EFFECTS, AMBIENCE, INTERFACE }

const BUSES: Array[StringName] = [&"Effects", &"Ambience", &"Interface"]

@export var id: StringName = &""
## The recordings. Several make a repeated sound (steps, chips) less samey.
@export var streams: Array[AudioStream] = []
@export var channel: Channel = Channel.EFFECTS
## Louder or quieter than recorded.
@export_range(-40.0, 12.0) var volume_db: float = 0.0
## Each play is up to this share higher or lower (0.08 = 8 %).
@export_range(0.0, 0.5) var pitch_spread: float = 0.06
## Repeats without a gap until stopped (wind, motors).
@export var loops: bool = false
@export_group("In the world")
## Full volume up to this many metres away; quieter beyond.
@export var full_volume_m: float = 3.0
## Silent beyond this many metres.
@export var max_distance_m: float = 40.0
@export_group("Limits")
## At most this many at once.
@export var max_voices: int = 6
## Seconds before it may play again.
@export var min_gap: float = 0.03


## The audio bus it plays on.
func bus() -> StringName:
	return BUSES[channel]
