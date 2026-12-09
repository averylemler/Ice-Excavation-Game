class_name PitLaunch
## What the title screen asked the pit level to do when it loads: continue the
## saved pit, or start a new one of a chosen size, and maybe host or join a
## co-op game once the pit is up (read by CoopService). Read once.
## Must NOT hold game state beyond this one choice.

const PIT_SCENE: String = "res://levels/pit_site.tscn"
const TITLE_SCENE: String = "res://levels/title_screen.tscn"

## Size (index into PitConfig.sizes) of a new pit to start, -1 = continue the save.
static var new_pit_size: int = -1


## Co-op request from the title screen: "" = none, "host" = host on LAN,
## anything else = the address of a friend's game to join.
static var coop_request: String = ""


## Takes the co-op request (and clears it).
static func take_coop_request() -> String:
	var request: String = coop_request
	coop_request = ""
	return request


## Takes the request (and clears it, so a reload continues the save).
static func take_new_pit_size() -> int:
	var size: int = new_pit_size
	new_pit_size = -1
	return size
