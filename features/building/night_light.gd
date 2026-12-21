class_name NightLight
extends RefCounted
## Answers "is there light here?" for machines at night (Avery: at night,
## machines and operator bears only work with a light nearby, otherwise they
## pause until morning). Lights are the camp lanterns, lampposts and other
## lit pieces (campfires) the team built. Distance is measured across the
## ground, so a robot's bore counts from its tripod. Same answer on every PC.
## Reached as GameSession.lights; the level hands works_at_night to
## AutomationWork.set_rule. Must NOT hold or change game state.

var _building: BuildingService = null
var _lantern_spots: PackedVector3Array = PackedVector3Array()


## Follows the built pieces; `lantern_spots` are the camp lanterns (world).
func _init(building: BuildingService, lantern_spots: PackedVector3Array) -> void:
	_building = building
	_lantern_spots = lantern_spots


## True by day, or at night if a light reaches world position `spot`.
func works_at_night(spot: Vector3) -> bool:
	var clock: DayNightService = GameSession.day_night
	return clock == null or not clock.is_night() or is_lit(spot)


## True if a lantern, lamppost or campfire reaches `spot` (any time of day).
func is_lit(spot: Vector3) -> bool:
	var at: Vector2 = Vector2(spot.x, spot.z)
	for lantern: Vector3 in _lantern_spots:
		if at.distance_to(Vector2(lantern.x, lantern.z)) <= _building.config.lantern_work_radius:
			return true
	for p: Dictionary in _building.pieces:
		var radius: float = _building.light_radius(BuildingService.id_of(p))
		var pos: Vector3 = p["pos"]
		if radius > 0.0 and at.distance_to(Vector2(pos.x, pos.z)) <= radius:
			return true
	return false
