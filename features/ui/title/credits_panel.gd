class_name CreditsPanel
extends VBoxContainer
## The credits on the title screen. The four ice and stone recordings are CC BY:
## the game may only use them while this names their makers, the licence and that
## they were changed. Every source is listed in docs/CREDITS.md.
## Must NOT change game state.

const INTRO: String = "The sound of ice is made from these recordings from freesound.org, cut, layered and pitched for this game:"
## Maker, name or number of the recording, and its address.
const RECORDINGS: Array[String] = [
	"dheming: \"Breaking_Ice_01\"
freesound.org/s/268023",
	"InspectorJ: \"Running, Ice, A\"
freesound.org/s/416967",
	"Angel_Perez_Grandi: recording 49190
freesound.org/s/49190",
	"Benboncan: recording 71823
freesound.org/s/71823",
]
const LICENCE: String = "Used under Creative Commons Attribution 3.0: creativecommons.org/licenses/by/3.0"
const THANKS: String = "Thank you also to Kenney, Wyzowl, Ryding, steveygos93, TumeniNodes, lolamadeus and the makers on OpenGameArt, who gave their sounds away for free."


func _ready() -> void:
	add_theme_constant_override("separation", 8)
	_line(INTRO)
	for recording: String in RECORDINGS:
		_line(recording)
	_line(LICENCE)
	_line(THANKS)


func _line(text: String) -> void:
	var label: Label = Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size = Vector2(420, 0)
	add_child(label)
