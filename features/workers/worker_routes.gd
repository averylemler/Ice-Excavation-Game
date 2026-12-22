class_name WorkerRoutes
extends RefCounted
## The two walks of a hauler's trip: out from where the bear stands to its
## source, and home with the ice to where it hands it in: its drop-off, or
## the bucket lift's bucket (Avery 2026-12-22: "the bucket lift can be used
## by bears") when the bear can walk to it without climbing out of the pit.
## A walk is {"path", "climbs", "placed", "t"} (WorkerHaul). Owned by
## WorkerHaulers. The searches run a little every frame (WorkerPathQueue):
## ask(), then plan() every frame until it has an answer. Host only. Must NOT change game state.

## A source with no low way to the bucket isn't tried again for this long (s).
const NO_LIFT_SECONDS: float = 20.0

var _workers: WorkerService = null
var _no_lift: Dictionary[Vector2i, float] = {}  # (kind, index) -> seconds until tried again


## The bears (their paths and numbers). Called by WorkerHaulers.
func setup(workers: WorkerService) -> void:
	_workers = workers


## Counts down the sources with no way to the bucket.
func tick(delta: float) -> void:
	for key: Vector2i in _no_lift.keys():
		_no_lift[key] -= delta
		if _no_lift[key] <= 0.0:
			_no_lift.erase(key)


## A question for plan(): the walks from `from` to `source` (kind, index) at
## `pickup` and on to `drop`. `at_drop`: the bear waits beside `drop`, so one
## search does for both ways. `may_lift`: this ice may be sold by the lift.
func ask(source: Vector2i, from: Vector3, pickup: Vector3, drop: Vector3, at_drop: bool, may_lift: bool) -> Dictionary:
	return {"source": source, "from": from, "pickup": pickup, "drop": drop, "at_drop": at_drop, "may_lift": may_lift,
		"bucket": _bucket_for(source, pickup) if may_lift else Vector3.INF, "walks": {}, "asked": {}, "lost": false}


## The answer to `asked` (see ask()) for hauler `index`, standing at `here`
## by now: {"wait": true} while a path is being searched, {} if there is no
## way through open air, else {"out", "home", "lift": bool}. "lost" in
## `asked` turns true if the search was forgotten (a new pit).
func plan(index: int, asked: Dictionary, here: Vector3) -> Dictionary:
	var pickup: Vector3 = asked["pickup"]
	var drop: Vector3 = asked["drop"]
	var at_drop: bool = asked["at_drop"]
	var home: Dictionary = {}
	if (asked["bucket"] as Vector3) != Vector3.INF:
		var low: Dictionary = _search(index, asked, pickup, asked["bucket"] as Vector3)
		if low.is_empty():
			return {"wait": true}
		home = _to_bucket(index, asked["source"] as Vector2i, low)
	var lift: bool = not home.is_empty()
	var out: Dictionary = _search(index, asked, drop if at_drop else asked["from"] as Vector3, pickup)
	if out.is_empty():
		return {"wait": true}
	if out["blocked"]:
		return {}
	if home.is_empty() and at_drop:
		var back: PackedVector3Array = (out["path"] as PackedVector3Array).duplicate()
		back.reverse()
		home = _walk(back, [])  # its ladders stand by then
	elif home.is_empty():
		home = _search(index, asked, pickup, drop)
		if home.is_empty():
			return {"wait": true}
		if home["blocked"]:
			return {}
	return {"out": _start_at(here, out), "home": _walk(home["path"] as PackedVector3Array, home["climbs"] as Array), "lift": lift}


# The walk (WorkerPaths.walk_along) from `from` to `to`, or {} while it is
# being searched. Found ones are kept in `asked`.
func _search(index: int, asked: Dictionary, from: Vector3, to: Vector3) -> Dictionary:
	var walks: Dictionary = asked["walks"]
	var sent: Dictionary = asked["asked"]
	var key: StringName = StringName("haul %d %s %s" % [index, from, to])
	if walks.has(key):
		return walks[key]
	if not sent.has(key):
		sent[key] = true
		var machines: MachineService = GameSession.machines
		_workers.path_queue.request(key, from, to, machines.ladders if machines != null else ([] as Array[Dictionary]))
	var path: Dictionary = _workers.path_queue.take(key)
	if path.is_empty():
		asked["lost"] = not _workers.path_queue.is_known(key)
		return {}
	walks[key] = WorkerPaths.walk_along(path, from, to)
	return walks[key]


# Walk `out` with `here`, where the bear got to while it was searched, as
# its first point, so the bear never jumps (BUGS B-047).
func _start_at(here: Vector3, out: Dictionary) -> Dictionary:
	var points: PackedVector3Array = (out["path"] as PackedVector3Array).duplicate()
	var climbs: Array = (out["climbs"] as Array).duplicate(true)
	points.insert(0, here)
	for climb: Dictionary in climbs:
		climb["point"] = (climb["point"] as int) + 1
	return _walk(points, climbs)


# Where the bucket hangs, or INF if ice at `pickup` can't go up in it: the
# lift isn't bought, or it or the ice isn't deep in the pit.
func _bucket_for(source: Vector2i, pickup: Vector3) -> Vector3:
	var machines: MachineService = GameSession.machines
	if machines == null or not machines.has_lift() or _no_lift.has(source):
		return Vector3.INF
	var bucket: Vector3 = machines.bucket_world()
	return Vector3.INF if maxf(bucket.y, pickup.y) > _deepest_top() else bucket


# The `low` walk from a pickup, stopping beside the bucket, or {} if it is
# blocked or isn't deep in the pit all the way.
func _to_bucket(index: int, source: Vector2i, low: Dictionary) -> Dictionary:
	var top: float = -INF
	var points: PackedVector3Array = low["path"]
	for point: Vector3 in points:
		top = maxf(top, point.y)
	if low["blocked"] or top > _deepest_top():
		_no_lift[source] = NO_LIFT_SECONDS
		return {}
	# Stop beside the bucket, each bear a little further back than the last.
	var gap: float = _workers.config.lift_stand_gap * (1.0 + 0.4 * (index % 4))
	return _walk(WorkerHaul.stop_short(points, gap), low["climbs"] as Array)


# World height a walk to the bucket must stay below.
func _deepest_top() -> float:
	return GameSession.machines.surface_world_y - _workers.config.lift_min_depth


func _walk(path: PackedVector3Array, climbs: Array) -> Dictionary:
	return {"path": path, "climbs": climbs, "placed": 0, "t": 0.0}
