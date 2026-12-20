class_name WorkerHaul
## Math for a hauler bear's trip (Avery: "hauler bears take ice from the
## digger bears and bring it to the bear shop"): the bear walks from the
## shop to the top of a bore, climbs down to the digger (or robot), picks up
## its ice, climbs back and walks to the shop. A trip is
## {"src", "top", "bottom", "path", "t", "carry", "value", "laddered"} (WorkerService):
## `top` and `bottom` are world points at the bore's ladder side, `path` the
## walking route from the shop to `top` (WorkerPath; missing = a straight
## line), `t` the seconds walked so far. Host and every PC run the same timeline, so only
## the start, the pickup and the end are sent. Pure functions, no nodes.
## Must NOT change game state.

## Which part of the trip `t` is in.
enum Leg { WALK_OUT, CLIMB_DOWN, PICK_UP, CLIMB_UP, WALK_BACK, DONE }


## Seconds to walk from the shop to `top` (the trip's horizontal leg)
## along the trip's route.
static func walk_seconds(config: WorkerConfig, shop: Vector3, trip: Dictionary) -> float:
	return WorkerPath.length(route(shop, trip)) / config.walk_speed


## The trip's walking route, shop first, `top` last.
static func route(shop: Vector3, trip: Dictionary) -> PackedVector3Array:
	var path: PackedVector3Array = trip.get("path", PackedVector3Array())
	if path.size() >= 2:
		return path
	var top: Vector3 = trip["top"]
	return PackedVector3Array([shop, top])


## Seconds to climb between `top` and `bottom`.
static func climb_seconds(config: WorkerConfig, top: Vector3, bottom: Vector3) -> float:
	return maxf(top.y - bottom.y, 0.0) / config.climb_speed


## Seconds from the shop to the pickup spot.
static func out_seconds(config: WorkerConfig, shop: Vector3, trip: Dictionary) -> float:
	var top: Vector3 = trip["top"]
	var bottom: Vector3 = trip["bottom"]
	return walk_seconds(config, shop, trip) + climb_seconds(config, top, bottom)


## Seconds for the whole trip, there and back.
static func total_seconds(config: WorkerConfig, shop: Vector3, trip: Dictionary) -> float:
	return out_seconds(config, shop, trip) * 2.0 + config.pickup_seconds


## The leg of the trip at `t` seconds.
static func leg_at(config: WorkerConfig, shop: Vector3, trip: Dictionary, t: float) -> int:
	var top: Vector3 = trip["top"]
	var bottom: Vector3 = trip["bottom"]
	var walk: float = walk_seconds(config, shop, trip)
	var climb: float = climb_seconds(config, top, bottom)
	var ends: Array[float] = [walk, walk + climb, walk + climb + config.pickup_seconds,
			walk + climb * 2.0 + config.pickup_seconds, walk * 2.0 + climb * 2.0 + config.pickup_seconds]
	for leg: int in ends.size():
		if t < ends[leg]:
			return leg
	return Leg.DONE


## Where the bear is `t` seconds into the trip (world). On the walking legs
## this is on the trip's route (WorkerPath); the view sets it on the ground.
static func position_at(config: WorkerConfig, shop: Vector3, trip: Dictionary, t: float) -> Vector3:
	var top: Vector3 = trip["top"]
	var bottom: Vector3 = trip["bottom"]
	var walk: float = walk_seconds(config, shop, trip)
	var climb: float = climb_seconds(config, top, bottom)
	var out: float = walk + climb
	var back: float = out + config.pickup_seconds
	if t >= back:
		t = out - (t - back)  # the same path, the other way
		if t <= 0.0:
			return shop
	elif t >= out:
		return bottom
	if t < walk:
		return WorkerPath.point_at(route(shop, trip), t * config.walk_speed)
	return top.lerp(bottom, (t - walk) / climb) if climb > 0.0 else bottom


## The point the bear faces while walking at `t` (world), for its yaw.
static func heading_at(config: WorkerConfig, shop: Vector3, trip: Dictionary, t: float) -> Vector3:
	var path: PackedVector3Array = route(shop, trip)
	var out: float = out_seconds(config, shop, trip)
	var walked: float = t * config.walk_speed
	if t >= out + config.pickup_seconds:  # walking back: the route reversed
		var along: float = (out - (t - out - config.pickup_seconds)) * config.walk_speed
		walked = WorkerPath.length(path) - along
		path.reverse()
	return WorkerPath.corner_after(path, walked)


## Where at the bore a hauler climbs: on the wall toward the shop, so its
## ladder backs onto the ice. `spot` is the bore's centre (world, any
## height), `radius` the bore's. Returns (foot x, z) and the ladder's yaw in
## a Vector3 (x, z, yaw).
static func ladder_spot(config: WorkerConfig, ladder_offset: float, spot: Vector3, radius: float,
		shop: Vector3) -> Vector3:
	var toward: Vector2 = Vector2(shop.x - spot.x, shop.z - spot.z)
	var dir: Vector2 = toward.normalized() if toward.length() > 0.01 else Vector2(0.0, 1.0)
	var wall: Vector2 = Vector2(spot.x, spot.z) + dir * maxf(radius - config.ladder_wall_gap, 0.2)
	var foot: Vector2 = wall - dir * ladder_offset
	return Vector3(foot.x, foot.y, atan2(-dir.x, -dir.y))
