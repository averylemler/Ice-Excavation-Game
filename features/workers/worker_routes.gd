class_name WorkerRoutes
extends RefCounted
## The two walks of a hauler's trip: out from where the bear stands to its
## source, and home with the ice to where it hands it in: its drop-off, or
## the bucket lift's bucket (Avery 2026-12-22: "the bucket lift can be used
## by bears") when the bear can walk to it without climbing out of the pit.
## A walk is {"path", "climbs", "placed", "t"} (WorkerHaul). Owned by
## WorkerHaulers. Host only. Must NOT change game state.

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


## Hauler `index`'s walks from `from` to `source` (kind, index) at `pickup`
## and on to `drop`, as {"out", "home", "lift": bool}; {} if there is no way
## through open air. `at_drop`: the bear waits beside `drop`, so one search
## does for both ways. `may_lift`: this ice may be sold by the lift.
func plan(index: int, source: Vector2i, from: Vector3, pickup: Vector3, drop: Vector3, at_drop: bool, may_lift: bool) -> Dictionary:
	var home: Dictionary = _to_bucket(index, source, pickup) if may_lift else {}
	var lift: bool = not home.is_empty()
	var out: Dictionary = {}
	if at_drop:
		out = _workers.paths.walk(drop, pickup)
		if not out["blocked"]:
			var points: PackedVector3Array = out["path"]
			if home.is_empty():
				var back: PackedVector3Array = points.duplicate()
				back.reverse()
				home = _walk(back, [])  # its ladders stand by then
			points.insert(0, from)  # from its waiting spot, past the counter
			out["path"] = points
			for climb: Dictionary in out["climbs"] as Array:
				climb["point"] = (climb["point"] as int) + 1
	else:
		out = _workers.paths.walk(from, pickup)
		if home.is_empty() and not out["blocked"]:
			home = _workers.paths.walk(pickup, drop)
	if out["blocked"] or home.get("blocked", false):
		return {}
	return {"out": _walk(out["path"] as PackedVector3Array, out["climbs"] as Array),
		"home": _walk(home["path"] as PackedVector3Array, home["climbs"] as Array), "lift": lift}


# The walk from `pickup` to beside the bucket, or {} if the lift isn't
# bought, hangs too shallow, or the way there isn't all deep in the pit.
func _to_bucket(index: int, source: Vector2i, pickup: Vector3) -> Dictionary:
	var machines: MachineService = GameSession.machines
	if machines == null or not machines.has_lift() or _no_lift.has(source):
		return {}
	var deepest_top: float = machines.surface_world_y - _workers.config.lift_min_depth
	var bucket: Vector3 = machines.bucket_world()
	if bucket.y > deepest_top or pickup.y > deepest_top:
		return {}
	var walk: Dictionary = _workers.paths.walk(pickup, bucket)
	var top: float = -INF
	var points: PackedVector3Array = walk["path"]
	for point: Vector3 in points:
		top = maxf(top, point.y)
	if walk["blocked"] or top > deepest_top:
		_no_lift[source] = NO_LIFT_SECONDS
		return {}
	# Stop beside the bucket, each bear a little further back than the last.
	var gap: float = _workers.config.lift_stand_gap * (1.0 + 0.4 * (index % 4))
	walk["path"] = WorkerHaul.stop_short(points, gap)
	return walk


func _walk(path: PackedVector3Array, climbs: Array) -> Dictionary:
	return {"path": path, "climbs": climbs, "placed": 0, "t": 0.0}
