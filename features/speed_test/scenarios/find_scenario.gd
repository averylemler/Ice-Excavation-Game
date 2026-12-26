extends SpeedScenario
## Moving in the tight, rough pocket you dig around a big find, looking at it
## (BUGS B-006, B-022, B-052).

## Only finds whose top is above this depth (m): deeper ones take long to reach.
const MAX_DEPTH: float = 7.0
const TURN_STEPS: int = 45

var _home: Vector3 = Vector3.ZERO
var _find: Specimen = null


func set_up() -> void:
	_find = _pick()
	var box: AABB = _find.bounds()
	var mid: Vector3 = box.get_center()
	# A shaft beside the find, then its near side uncovered chip by chip
	# (not more, or it counts as freed and flies to the museum).
	var side: Vector2 = Vector2(box.end.x + 0.8, mid.z)
	var surface: float = rig.terrain.surface_y()
	await rig.dig_room(side, 1.1, surface - box.position.y - 0.4)
	for i: int in 140:
		rig.chip(Vector3(box.end.x + rig.random(0.2, 1.5), box.position.y + 0.1 + 0.3 * (i % 7),
				mid.z + rig.random(-0.9, 0.9)), 0.3, 0.25)
	var probes: PackedVector3Array = _find.probe_positions_block()
	for i: int in range(0, probes.size(), 3):
		if probes[i].x > mid.x + box.size.x * 0.25:
			rig.chip(probes[i], 0.3, 0.25)
	await rig.meshed()
	_home = Vector3(side.x, rig.terrain.floor_height(side.x, side.y, box.end.y + 1.0), side.y)
	rig.stand_at(_home)


func step(index: int) -> void:
	if index % (TURN_STEPS * 4) == 0:
		rig.stand_at(_home)
	if index % TURN_STEPS != 0:
		return
	if index % (TURN_STEPS * 2) == 0:
		rig.look_at(rig.terrain.to_global(_find.bounds().get_center()))
	else:
		rig.look(rig.random(0.0, TAU), -0.3)
	rig.walk(index % (TURN_STEPS * 4) == 0)


func tear_down() -> void:
	rig.stop_walking()


# The biggest find that is buried (not one in a mound) and not too deep.
func _pick() -> Specimen:
	var best: Specimen = null
	for find: Specimen in GameSession.specimen.finds:
		var depth: float = rig.terrain.surface_y() - find.bounds().end.y
		if depth < 1.0 or depth > MAX_DEPTH:
			continue
		if best == null or find.bounds().get_volume() > best.bounds().get_volume():
			best = find
	return best if best != null else GameSession.specimen.finds[0]
