class_name GuideBear
extends Node
## The polar bear leads a new player through the first dig (Avery): it waits
## at camp, walks ahead to the "Dig here" mound, shows how to chip, walks back
## to its stand for the first sale, and says what to do on a sign over its
## head. It waits and waves when the player falls behind. It is the bear from
## the stand, borrowed from VillageView (lend_bear / take_back_bear) and given
## back when the goals it leads are done. Each PC plays its own.
## Cosmetic only. Must NOT change game state.

var bear: PolarBear = null

var _config: GuideConfig = null
var _guide: Guide = null
var _view: VillageView = null
var _terrain: PitTerrain = null
var _spot: Callable
var _obstacles: Array[Vector3] = []
var _player: PlayerController = null
var _sign: SignTag = null
var _path: PackedVector3Array = PackedVector3Array()
var _next: int = 0
var _heading: StringName = &""  # the spot it walks to or stands at
var _leaving: bool = false
var _spawn: Vector3 = Vector3.INF  # where the player came into the game
var _talking: float = 0.0  # seconds left of its greeting


## `spot` gives a place by name (PitSiteGuide.spot); `obstacles` are circles
## (x, z, radius) it walks around.
func setup(config: GuideConfig, guide: Guide, view: VillageView, terrain: PitTerrain, spot: Callable,
		obstacles: Array[Vector3]) -> void:
	name = "GuideBear"
	_config = config
	_guide = guide
	_view = view
	_view.bear_wanted.connect(dismiss)
	_terrain = terrain
	_spot = spot
	_obstacles = obstacles


## The local player (null while there is none).
func set_player(player: PlayerController) -> void:
	_player = player
	_spawn = player.global_position if player != null else Vector3.INF


## The bear stands in front of the player to greet them (a brand new game).
func greet() -> void:
	if not is_instance_valid(_player) or not _wanted() or not _borrow():
		return
	var mound: Vector3 = _spot.call(&"mound")
	var way: Vector3 = (mound - _player.global_position) if mound.is_finite() else Vector3.FORWARD
	way.y = 0.0
	way = way.normalized()
	var at: Vector3 = _player.global_position + way * _config.greet_distance
	bear.global_position = Vector3(at.x, _ground(at), at.z)
	bear.face(-way, true)
	if _player.global_position.distance_to(_spawn) < 1.0:  # just arrived, not already looking around
		_player.rotation.y = atan2(-way.x, -way.z)  # they see it first
	_heading = &""
	_path.clear()
	_talking = _config.greet_seconds


## Gives the bear back to its stand at once (a new pit, the guide turned off).
func dismiss() -> void:
	if bear == null:
		return
	_sign.queue_free()
	_sign = null
	bear.pose = PolarBear.Pose.STAND
	bear = null
	_leaving = false
	_view.take_back_bear()


## Lines for the "Guide" debug panel.
func debug_lines() -> PackedStringArray:
	if bear == null:
		return PackedStringArray(["bear: at its stand"])
	return PackedStringArray(["bear: %s %s, %d points to go" % ["going home from" if _leaving else "leads to",
			_heading, maxi(_path.size() - _next, 0)]])


func _process(delta: float) -> void:
	if not is_instance_valid(_player):
		return
	if not _wanted():
		if bear != null:
			_go_home(delta)
		return
	if bear == null and not _borrow():
		return
	_leaving = false
	_sign.text = _guide.bear_says()
	_sign.position.y = _config.speech_height
	if not _guide.is_busy():
		_talking -= delta
	if _talking > 0.0 and _guide.goal.kind == GuideGoal.Kind.MEET:
		_look_at_player()
		return
	var to: StringName = _guide.spot()
	if to in [&"mound", &"stand"] and to != _heading:
		_head_for(to)
	if _next < _path.size():
		if _should_wait():
			_look_at_player()
			bear.pose = PolarBear.Pose.HANG  # both arms up: over here!
		else:
			_walk(delta)
	else:
		_stand_by()


# The guide has something for the bear to do and the player wants it.
func _wanted() -> bool:
	return GameSettings.current().next_goal and _guide.goal != null and (_guide.goal.bear_leads
			or (_guide.goal.urgent and bear != null and not _leaving))


func _borrow() -> bool:
	if bear != null:
		return true
	bear = _view.lend_bear()
	if bear == null:
		return false  # away building
	_sign = SignTag.make(bear, Vector3.UP * _config.speech_height, _guide.bear_says())
	_heading = &"stand"
	_path.clear()
	return true


func _head_for(to: StringName) -> void:
	_heading = to
	_next = 1
	var goal: Vector3 = _at_counter(1.0) if to == &"stand" else _beside(_spot.call(to) as Vector3)
	if not goal.is_finite():
		_path.clear()
		return
	_path = GuidePath.find(bear.global_position, goal, _terrain, GameSession.pit.mounds, _obstacles, _config)


# Beside the counter, where its sign isn't under the awning: on the
# customer's side (1) or behind (-1).
func _at_counter(side: float) -> Vector3:
	var home: Vector3 = _view.bear_home()
	var front: Vector3 = -Vector3(home.x, 0.0, home.z).normalized()  # the stand faces the camp
	var stand: Vector3 = _spot.call(&"stand")
	var way: Vector3 = front * (_config.counter_front if side > 0.0 else -absf((home - stand).dot(front)))
	return stand + front.cross(Vector3.DOWN) * _config.counter_side + way


# A free place next to `at`, to one side as seen from the camp, so the bear
# isn't in the way.
func _beside(at: Vector3) -> Vector3:
	if not at.is_finite():
		return at
	var out: Vector3 = Vector3(at.x, 0.0, at.z).normalized()
	for turn: float in [90.0, -90.0, 120.0, -120.0, 150.0, -150.0, 180.0]:
		var p: Vector3 = at + out.rotated(Vector3.UP, deg_to_rad(turn)) * _config.beside
		if GuidePath.is_free(p, _terrain, GameSession.pit.mounds, _obstacles, _config):
			return p
	return at


# The player is far behind (not ahead).
func _should_wait() -> bool:
	var end: Vector3 = _path[_path.size() - 1]
	var player: Vector3 = _player.global_position
	return player.distance_to(bear.global_position) > _config.lead_distance \
			and player.distance_to(end) > bear.global_position.distance_to(end)


func _walk(delta: float) -> void:
	bear.pose = PolarBear.Pose.WALK
	var at: Vector3 = bear.global_position
	var flat: Vector2 = Vector2(at.x, at.z)
	var to: Vector2 = Vector2(_path[_next].x, _path[_next].z)
	bear.face(Vector3(to.x - flat.x, 0.0, to.y - flat.y))
	flat = flat.move_toward(to, _config.bear_speed * delta)
	at = Vector3(flat.x, at.y, flat.y)
	at.y = move_toward(at.y, _ground(at), _config.bear_speed * delta)
	bear.global_position = at
	if flat.is_equal_approx(to):
		_next += 1


# At the spot: show how to dig until the player starts, then watch.
func _stand_by() -> void:
	var goal: GuideGoal = _guide.goal
	var mound: Vector3 = _spot.call(&"mound")
	if _heading == &"mound" and goal.kind == GuideGoal.Kind.PACK and _guide.progress_share() <= 0.0 and mound.is_finite():
		var away: Vector3 = Vector3(mound.x, 0.0, mound.z).normalized() * 1.5  # the mound is behind its sign
		bear.face(mound + away - bear.global_position)
		bear.pose = PolarBear.Pose.BUILD
		return
	_look_at_player()
	bear.pose = PolarBear.Pose.STAND


func _look_at_player() -> void:
	bear.face(_player.global_position - bear.global_position)


func _go_home(delta: float) -> void:
	if not GameSettings.current().next_goal or _guide.goal == null:
		dismiss()
		return
	if not _leaving:
		_leaving = true
		_sign.text = ""
		if _heading != &"stand":
			_head_for(&"stand")
		_path.append(_at_counter(-1.0))  # round the end of the counter, then behind it
		_path.append(_view.bear_home())
	if _next < _path.size():
		_walk(delta)
	else:
		dismiss()


# Height the bear stands at: the camp deck, the ice, or the snow (world y).
func _ground(at: Vector3) -> float:
	var pit: PitConfig = _terrain.config
	if absf(at.x) <= pit.camp_size.x * 0.5 and absf(at.z) <= pit.camp_size.y * 0.5:
		return pit.deck_height
	var p: Vector3 = _terrain.to_local(at)
	if PitOutline.distance(pit, p.x, p.z) > 0.0:
		return 0.0
	# The first ice point is a cell under the surface it stands on.
	return minf(_terrain.floor_height(p.x, p.z, _terrain.surface_y()) + _terrain.cell_size() - _terrain.surface_y(), 0.0)
