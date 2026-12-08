class_name PitLaunch
## What the title screen asked the pit level to do when it loads: continue the
## saved pit, or start a new one of a chosen size. Read once by the level.
## Must NOT hold game state beyond this one choice.

const PIT_SCENE: String = "res://levels/pit_site.tscn"
const TITLE_SCENE: String = "res://levels/title_screen.tscn"

## Size (index into PitConfig.sizes) of a new pit to start, -1 = continue the save.
static var new_pit_size: int = -1


## Takes the request (and clears it, so a reload continues the save).
static func take_new_pit_size() -> int:
	var size: int = new_pit_size
	new_pit_size = -1
	return size
