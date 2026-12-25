class_name BearTrip
extends RefCounted
## One building trip of the polar bear, played the same way on every PC:
## leave the stand at the pit's edge with an ice block -> walk around the rim
## to the town -> walk to the plot -> build (blocks appear one by one, up to
## what has been paid for so far) -> walk back -> back behind the counter.
## Cosmetic only. Must NOT change game state.

var _bear: PolarBear
var _layout: VillageLayout
var _config: VillageConfig
var _cancelled: bool = false
var _tween: Tween = null


func _init(bear: PolarBear, layout: VillageLayout, config: VillageConfig) -> void:
	_bear = bear
	_layout = layout
	_config = config


## Stops the trip after its current step (the village was reset or finished).
func cancel() -> void:
	_cancelled = true
	if _tween != null and _tween.is_valid():
		_tween.kill()  # stop moving the bear; the view puts it back home


## Plays the whole trip to raise `building` at plot `index` from where it is
## to `target.call()` (read on arrival, so sales made while the bear travels
## are built too). Returns true if it played to the end (false if cancelled).
func run(index: int, building: VillageBuilding, target: Callable, color: Color, home: Vector3, home_facing: float) -> bool:
	_bear.carry(color)
	if not await _wait(_config.leave_delay):
		return false
	var to_town: PackedVector3Array = _layout.stand_path(home)
	if not await _walk(to_town):
		return false
	var path: PackedVector3Array = _layout.path_to_plot(index)
	if not await _walk(path):
		return false
	_bear.face(_layout.plot(index) - _bear.global_position)
	_bear.pose = PolarBear.Pose.BUILD
	_bear.carry(color, false)
	var start: float = building.progress
	var paid: float = target.call()
	var goal: float = maxf(paid, start)
	var steps: int = clampi(building.blocks_at(goal) - building.blocks_shown(), 1, 30)
	var seconds: float = _config.build_seconds * clampf(goal - start, 0.25, 1.0)
	for i: int in range(1, steps + 1):
		building.set_progress(lerpf(start, goal, float(i) / steps))
		if not await _wait(seconds / steps):
			return false
	path.reverse()
	if not await _walk(path):
		return false
	to_town.reverse()
	if not await _walk(to_town):
		return false
	_bear.pose = PolarBear.Pose.STAND
	_bear.face(Vector3(sin(home_facing), 0.0, cos(home_facing)))
	return true


# Walks through the points (the first is where the bear already is).
func _walk(points: PackedVector3Array) -> bool:
	_bear.pose = PolarBear.Pose.WALK
	_bear.global_position = points[0]
	for i: int in range(1, points.size()):
		var from: Vector3 = _bear.global_position
		var to: Vector3 = points[i]
		_bear.face(to - from)
		var seconds: float = from.distance_to(to) / maxf(_config.walk_speed, 0.1)
		if not await _tween_position(to, seconds):
			return false
	return true


func _tween_position(to: Vector3, seconds: float) -> bool:
	if _cancelled:
		return false
	var tween: Tween = _bear.create_tween()
	_tween = tween
	tween.tween_property(_bear, "global_position", to, maxf(seconds, 0.01))
	await tween.finished
	return not _cancelled


func _wait(seconds: float) -> bool:
	if _cancelled:
		return false
	await _bear.get_tree().create_timer(maxf(seconds, 0.01)).timeout
	return not _cancelled
