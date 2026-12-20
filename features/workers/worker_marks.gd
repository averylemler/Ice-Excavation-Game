class_name WorkerMarks
extends Node
## Spots players marked for digger bears (Avery: "players should have the
## ability to mark where they want a digger bear to start digging"). Right-
## click the ice (WorkerPlacer) to mark a spot, right-click near a mark to
## take it away. A digger on an automatic sector moves to a new mark at once;
## otherwise the next digger (a newly assigned one, or one that finished its
## bore) takes the oldest mark. A mark is the point on the ice that was
## clicked, so a digger can start on a tunnel floor. Child "Marks" of
## WorkerService. request_mark -> _apply_mark (host) -> _on_marks_applied
## (every PC). Saved inside WorkerService's "workers" section.

## Every PC: the marks changed.
signal marks_changed()
## Host: a new mark went up (WorkerService moves a digger there).
signal mark_added()

## Marked spots, pit space (x, the ice's height, z), oldest first.
var list: Array[Vector3] = []

var _workers: WorkerService = null
var _terrain: PitTerrain = null
var _pit: PitConfig = null
var _robots: RobotService = null


## The service, ice, pit and robots marks are checked against. Called by WorkerService.
func setup(workers: WorkerService, terrain: PitTerrain, pit: PitConfig, robots: RobotService) -> void:
	_workers = workers
	_terrain = terrain
	_pit = pit
	_robots = robots


## Marks waiting for a digger.
func count() -> int:
	return list.size()


## The marks' (x, z), pit space (kept clear of other bores).
func spots() -> Array[Vector2]:
	var out: Array[Vector2] = []
	for mark: Vector3 in list:
		out.append(Vector2(mark.x, mark.z))
	return out


## Mark `index` in world space (views).
func world(index: int) -> Vector3:
	return _terrain.to_global(list[index])


## Asks to mark `point` (world, on the ice) for a digger, or to take away a
## mark near it.
func request_mark(point: Vector3) -> void:
	if Net.is_host():
		_apply_mark(Net.local_peer_id(), point)
	else:
		_rpc_mark.rpc_id(Net.HOST_PEER_ID, point)


## HOST ONLY: the oldest mark, taken off the list (a digger starts there),
## or Vector3.INF if there is none.
func host_take() -> Vector3:
	assert(Net.is_host())
	if list.is_empty():
		return Vector3.INF
	return _apply_take()


## Every PC: no marks in a new pit.
func reset_for_new_pit() -> void:
	_on_marks_applied([])


## Save / late-join data.
func get_snapshot() -> Array:
	return list.duplicate()


## Restores get_snapshot() data.
func load_snapshot(data: Array) -> void:
	_on_marks_applied(data)


## One line for the "Bear workers" debug panel.
func debug_line() -> String:
	return "dig marks %d / %d%s" % [list.size(), _workers.config.max_marks,
		(" next at %s" % list[0].snapped(Vector3.ONE * 0.1)) if not list.is_empty() else ""]


@rpc("any_peer", "call_remote", "reliable")
func _rpc_mark(point: Vector3) -> void:
	if Net.is_host():
		_apply_mark(multiplayer.get_remote_sender_id(), point)


## HOST ONLY. The only place marks go up or are taken away by a player.
func _apply_mark(peer_id: int, point: Vector3) -> void:
	var local: Vector3 = _terrain.to_local(point)
	var spot: Vector2 = Vector2(local.x, local.z)
	var near: Array[Vector3] = list.duplicate()
	for i: int in near.size():
		if Vector2(near[i].x, near[i].z).distance_to(spot) <= _workers.config.mark_remove_distance:
			near.remove_at(i)
			_set_marks(near)
			Net.notify_peer(peer_id, "Dig mark taken away.")
			return
	var why: String = _refuse_reason(local)
	if why != "":
		Net.notify_peer(peer_id, why)
		return
	near.append(local)
	_set_marks(near)
	mark_added.emit()
	var waiting: bool = list.has(local)
	Net.notify_peer(peer_id, "Dig spot marked. %s Right-click it again to take it away." % [
		"The next digger bear starts here." if waiting else "A digger bear is on its way."])


## HOST ONLY. The only place a mark is taken by a digger.
func _apply_take() -> Vector3:
	var near: Array[Vector3] = list.duplicate()
	var mark: Vector3 = near.pop_front()
	_set_marks(near)
	return mark


# Why a digger can't start at `local` (pit space), or "".
func _refuse_reason(local: Vector3) -> String:
	var dig: AutomationConfig = _workers.config.dig
	var spot: Vector2 = Vector2(local.x, local.z)
	var keep: float = dig.bore_radius + dig.rim_margin
	if list.size() >= _workers.config.max_marks:
		return "All %d dig marks are waiting. Right-click one to take it away." % _workers.config.max_marks
	if PitOutline.distance(_pit, spot.x, spot.y) > -keep:
		return "Mark the ice inside the pit, away from the rim."
	if _pit.camp_rect().grow(keep).has_point(spot):
		return "Bears can't dig under the camp deck."
	if local.y < RobotBore.bottom_y(_pit, dig) + 1.0:
		return "That's the bottom of the ice: nothing left to dig there."
	var others: Array[Vector2] = spots()
	for robot: Dictionary in _robots.robots:
		others.append(robot["spot"])
	for bear: Dictionary in _workers.bears:
		var role: int = bear["role"]
		if role == WorkerService.Role.DIGGER:
			others.append(bear["spot"])
	for other: Vector2 in others:
		if other.distance_to(spot) < keep * 2.0:
			return "Too close to another bore or dig mark."
	return ""


func _set_marks(near: Array[Vector3]) -> void:
	_on_marks_applied(near)
	_on_marks_applied_remote.rpc(near)


@rpc("authority", "call_remote", "reliable")
func _on_marks_applied_remote(near: Array) -> void:
	_on_marks_applied(near)


## Every PC: store the marks.
func _on_marks_applied(near: Array) -> void:
	list.assign(near)
	marks_changed.emit()
