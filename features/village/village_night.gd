class_name VillageNight
extends Node
## Tells Bearville's buildings the time twice a second, so the tall ones
## light their windows after dark and the clock tower's clock is right. Reads
## DayNightService. Must NOT change game state.

## Seconds between updates.
const EVERY: float = 0.5

var _buildings: Array[VillageBuilding] = []
var _wait: float = 0.0


## `buildings` is the view's own list, so it fills as the bear builds.
func follow(buildings: Array[VillageBuilding]) -> void:
	_buildings = buildings


func _process(delta: float) -> void:
	_wait -= delta
	if _wait > 0.0 or GameSession.day_night == null:
		return
	_wait = EVERY
	var dark: float = GameSession.day_night.darkness()
	var hours: float = GameSession.day_night.clock_hours()
	for building: VillageBuilding in _buildings:
		building.show_time(dark, hours)
