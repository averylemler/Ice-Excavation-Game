class_name WorkerHaul
## Timing for a bear walking a path (WorkerPaths): flat parts at walk_speed,
## up and down ladders at climb_speed. Two kinds of walk use it:
## - a hauler's trip (WorkerHaulers): the walk "out", load for
##   pickup_seconds, the walk "home"; then its rest: a stroll from where it
##   handed the ice in to where it waits;
## - a one-way walk (WorkerDiggers: to camp, guiding a player to a find).
## A walk is {"path": PackedVector3Array (world), "t": float (seconds walked),
## "climbs": Array (WorkerPaths), "placed": int (ladders already stood)}.
## Host and every PC run the same timeline, so only the start and the big
## steps are sent. Pure functions, no nodes. Must NOT change game state.

## Which part of a hauler's trip `t` is in.
enum Leg { OUT, PICK_UP, BACK, DONE }


## Seconds from point `a` to `b`.
static func step_seconds(config: WorkerConfig, a: Vector3, b: Vector3) -> float:
	return Vector2(b.x - a.x, b.z - a.z).length() / config.walk_speed + absf(b.y - a.y) / config.climb_speed


## Seconds to walk the whole of `path`.
static func path_seconds(config: WorkerConfig, path: PackedVector3Array) -> float:
	var total: float = 0.0
	for i: int in range(1, path.size()):
		total += step_seconds(config, path[i - 1], path[i])
	return total


## Seconds to reach point `index` of `path`.
static func seconds_to(config: WorkerConfig, path: PackedVector3Array, index: int) -> float:
	var total: float = 0.0
	for i: int in range(1, mini(index + 1, path.size())):
		total += step_seconds(config, path[i - 1], path[i])
	return total


## Where a bear `t` seconds along `path` is (world), and the index of the
## point it walks toward, as [Vector3, int].
static func along(config: WorkerConfig, path: PackedVector3Array, t: float) -> Array:
	if path.is_empty():
		return [Vector3.ZERO, 0]
	var left: float = maxf(t, 0.0)
	for i: int in range(1, path.size()):
		var step: float = step_seconds(config, path[i - 1], path[i])
		if left < step:
			return [path[i - 1].lerp(path[i], left / step), i]
		left -= step
	return [path[path.size() - 1], path.size() - 1]


## The leg of a hauler's trip at `t`.
static func leg_at(config: WorkerConfig, trip: Dictionary, t: float) -> int:
	var out: float = out_seconds(config, trip)
	if t < out:
		return Leg.OUT
	if t < out + config.pickup_seconds:
		return Leg.PICK_UP
	if t < out + config.pickup_seconds + path_seconds(config, trip["home"]["path"] as PackedVector3Array):
		return Leg.BACK
	return Leg.DONE


## Seconds a hauler walks to its source on `trip`.
static func out_seconds(config: WorkerConfig, trip: Dictionary) -> float:
	return path_seconds(config, trip["out"]["path"] as PackedVector3Array)


## Where a hauler `t` seconds into its trip is (world), the point it faces,
## and whether it is on a ladder, as [Vector3, Vector3, bool]. Past the end
## it stands where the walk home ends (waiting for the bucket).
static func trip_pose(config: WorkerConfig, trip: Dictionary, t: float) -> Array:
	var home_t: float = t - out_seconds(config, trip) - config.pickup_seconds
	if home_t > 0.0:
		return walk_pose(config, trip["home"] as Dictionary, home_t)
	return walk_pose(config, trip["out"] as Dictionary, t)


## Where a hauler between trips is `t` seconds after handing its ice in
## (world): on its way from "at" to its waiting spot "to".
static func rest_at(config: WorkerConfig, rest: Dictionary, t: float) -> Vector3:
	var at: Vector3 = rest["at"]
	return at.move_toward(rest["to"] as Vector3, config.walk_speed * maxf(t, 0.0))


## `path` cut `gap` metres short of its end (a bear stops beside a thing,
## not in it), at most back to its last point; not on a climb.
static func stop_short(path: PackedVector3Array, gap: float) -> PackedVector3Array:
	var last: int = path.size() - 1
	if last < 1 or _climbing(path, last):
		return path
	var cut: PackedVector3Array = path.duplicate()
	cut[last] = path[last].move_toward(path[last - 1], gap)
	return cut


## Where a bear on a one-way walk is at `t` (world), the point it faces (on a
## ladder: the ladder, up and down) and whether it is climbing one, as
## [Vector3, Vector3, bool].
static func walk_pose(config: WorkerConfig, walk: Dictionary, t: float) -> Array:
	var path: PackedVector3Array = walk["path"]
	var at: Array = along(config, path, t)
	var index: int = at[1]
	var here: Vector3 = at[0]
	if not _climbing(path, index) or here.is_equal_approx(path[index]):
		return [here, path[index], false]
	for climb: Dictionary in walk["climbs"]:
		if (climb["point"] as int) == index - 1:
			var yaw: float = climb["yaw"]  # a ladder faces away from its wall
			return [here, here - Vector3(sin(yaw), 0.0, cos(yaw)), true]
	return [here, path[index], true]


## How many of the walk's ladders the bear has reached by `t` (the host
## stands each when it gets there).
static func climbs_reached(config: WorkerConfig, walk: Dictionary, t: float) -> int:
	var climbs: Array = walk["climbs"]
	var path: PackedVector3Array = walk["path"]
	var count: int = 0
	for climb: Dictionary in climbs:
		var point: int = climb["point"]
		if t >= seconds_to(config, path, point):
			count += 1
	return count


static func _climbing(path: PackedVector3Array, index: int) -> bool:
	if index <= 0 or index >= path.size():
		return false
	var a: Vector3 = path[index - 1]
	var b: Vector3 = path[index]
	return absf(b.y - a.y) > Vector2(b.x - a.x, b.z - a.z).length() * 2.0
