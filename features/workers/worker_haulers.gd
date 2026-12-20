class_name WorkerHaulers
extends Node
## Hauler bears' trips (Avery: "the hauler bears should take ice from the
## digger bears and bring it to the bear shop"; players pick shop or hopper
## per hauler, WorkerCrew.request_haul_to). A hauler waits at its drop-off
## until a digger's pile (or an Ice Robot's bin) holds min_trip_litres, then
## walks to that bore (on a route around holes and cliffs, WorkerPath), climbs down, picks up to haul_litres, climbs back and
## sells it at the shop. Where a bore is deeper than a bear can step
## (MachineConfig.ladder_min_height) it stands a ladder there first, which
## players can climb too. Trip timing is WorkerHaul's; the host sends a trip
## only when it starts, at the pickup and at the end, and every PC walks it
## the same way. Child "Haulers" of WorkerService.
## _apply_* (host) -> _on_trips_applied (every PC). Trips aren't saved: after
## loading, haulers start again from the shop.
## Must NOT change money except through EconomyService host_* calls.

## Every PC: a trip started, picked up or ended.
signal trips_changed()

const LOOK_SECONDS: float = 0.5

## Per bear: {} (not on a trip) or {"src": int (digger index, or -1 - robot
## index), "shop" (the drop-off: bear shop or hopper), "top", "bottom":
## Vector3 (world), "path": PackedVector3Array (walking route, shop to top),
## "hopper": bool, "yaw": float (ladder),
## "t": float, "carry": float, "value": float, "picked": bool, "laddered": bool}.
var trips: Array[Dictionary] = []

var _workers: WorkerService = null
var _terrain: PitTerrain = null
var _robots: RobotService = null
var _pit: PitConfig = null
var _look: float = 0.0  # host
var _path: WorkerPath = null  # host
## Grid squares the last route search looked at (debug panel).
var last_path_cells: int = 0


## The service, ice and robots haulers fetch from. Called by WorkerService.
func setup(workers: WorkerService, terrain: PitTerrain, robots: RobotService, pit: PitConfig) -> void:
	_workers = workers
	_terrain = terrain
	_robots = robots
	_pit = pit


## Bear `index`'s trip, or {} (views).
func trip(index: int) -> Dictionary:
	return trips[index] if index < trips.size() else {}


## Every PC, when the bear list changed (WorkerService). The host drops the
## trips of bears that aren't haulers any more, or all of them if a bear
## left (the list shifted).
func on_bears_changed() -> void:
	var bears: Array[Dictionary] = _workers.bears
	if not Net.is_host():
		trips.resize(bears.size())
		return
	var list: Array[Dictionary] = trips.duplicate(true)
	var changed: bool = list.size() > bears.size()
	if changed:
		list.clear()
	list.resize(bears.size())
	for i: int in bears.size():
		var role: int = bears[i]["role"]
		if role != WorkerService.Role.HAULER and not list[i].is_empty():
			list[i] = {}
			changed = true
	if changed:
		_set_trips(list)
	else:
		trips = list


## One line for the "Bear workers" debug panel.
func debug_line(index: int) -> String:
	var role: int = _workers.bears[index]["role"]
	if role != WorkerService.Role.HAULER:
		return ""
	var now: Dictionary = trip(index)
	if now.is_empty():
		return " waiting at the shop"
	var src: int = now["src"]
	var carry: float = now["carry"]
	var shop: Vector3 = now["shop"]
	var t: float = now["t"]
	var path: PackedVector3Array = WorkerHaul.route(shop, now)
	return " to %s, %s, carrying %.0f L, route %d corners %.1f m" % ["digger #%d" % src if src >= 0 else "robot %d" % (-src),
		WorkerHaul.Leg.keys()[WorkerHaul.leg_at(_workers.config, shop, now, t)], carry, path.size() - 2, WorkerPath.length(path)]


func _process(delta: float) -> void:
	if not Net.is_host() or _terrain == null or trips.size() != _workers.bears.size():
		return
	_look -= delta
	var look: bool = _look <= 0.0
	if look:
		_look = LOOK_SECONDS
	for i: int in trips.size():
		var bear: Dictionary = _workers.bears[i]
		var role: int = bear["role"]
		var unpaid: bool = bear["unpaid"]
		if role != WorkerService.Role.HAULER or unpaid:
			continue
		if trips[i].is_empty():
			if look:
				_apply_start(i)
			continue
		var t: float = (trips[i]["t"] as float) + delta
		trips[i]["t"] = t
		var shop: Vector3 = trips[i]["shop"]
		var leg: int = WorkerHaul.leg_at(_workers.config, shop, trips[i], t)
		if leg >= WorkerHaul.Leg.CLIMB_DOWN and not trips[i]["laddered"]:
			_apply_ladder(i)
		if leg >= WorkerHaul.Leg.CLIMB_UP and not trips[i]["picked"]:
			_apply_pickup(i)
		if leg == WorkerHaul.Leg.DONE:
			_apply_deliver(i)


## HOST ONLY. Hauler `index` sets out for the bore with the most ice not
## already being fetched, if one has min_trip_litres.
func _apply_start(index: int) -> void:
	var config: WorkerConfig = _workers.config
	var found: bool = false
	var src: int = 0
	var most: float = config.min_trip_litres - 0.01
	for i: int in _workers.bears.size():
		var role: int = _workers.bears[i]["role"]
		var pile: float = _workers.bears[i]["pile"]
		if role == WorkerService.Role.DIGGER and pile - _fetching(i) > most:
			found = true
			src = i
			most = pile - _fetching(i)
	for k: int in _robots.robots.size():
		var bin: float = _robots.robots[k]["bin"]
		if bin - _fetching(-1 - k) > most:
			found = true
			src = -1 - k
			most = bin - _fetching(-1 - k)
	if not found:
		return
	var list: Array[Dictionary] = trips.duplicate(true)
	list[index] = _new_trip(src, _workers.drop_world(index))
	list[index]["hopper"] = _workers.hauls_to_hopper(index)
	_set_trips(list)


## HOST ONLY. At the top of a deep bore the hauler stands a ladder down to
## the digger, unless a bear ladder there already reaches close enough.
func _apply_ladder(index: int) -> void:
	var now: Dictionary = trips[index]
	now["laddered"] = true
	var machines: MachineService = GameSession.machines
	if machines == null:
		return
	var top: Vector3 = now["top"]
	var bottom: Vector3 = now["bottom"]
	if top.y - bottom.y <= machines.config.ladder_min_height:
		return
	for ladder: Dictionary in machines.ladders:
		var at: Vector3 = ladder["pos"]
		if ladder.get("bear", false) and Vector2(at.x - bottom.x, at.z - bottom.z).length() < 1.0 \
				and at.y <= bottom.y + _workers.config.ladder_redo_depth:
			return
	var yaw: float = now["yaw"]
	machines.host_place_bear_ladder(bottom, yaw, top.y + machines.config.ladder_top_extra - bottom.y)


## HOST ONLY. The hauler loads up at the bottom of the bore.
func _apply_pickup(index: int) -> void:
	var list: Array[Dictionary] = trips.duplicate(true)
	var src: int = list[index]["src"]
	var amount: float = _workers.config.haul_litres
	var taken: Vector2 = _workers.host_take_pile(src, amount) if src >= 0 else _robots.host_take_from_bin(-1 - src, amount)
	list[index]["carry"] = taken.x
	list[index]["value"] = taken.y
	list[index]["picked"] = true
	_set_trips(list)


## HOST ONLY. Back at the bear shop the ice is sold, or it goes into the
## hopper (sold at the shop instead if the hopper is full or gone); the trip ends.
func _apply_deliver(index: int) -> void:
	var carry: float = trips[index]["carry"]
	var value: float = trips[index]["value"]
	var hopper: HopperService = GameSession.hopper
	var to_hopper: bool = trips[index].get("hopper", false)
	if carry > 0.01 and to_hopper and hopper != null and hopper.placed and hopper.host_room() >= carry:
		hopper.host_add(carry, value)
	elif carry > 0.01:
		GameSession.economy.host_sell_ice(value, &"bear_haul", carry)
	var list: Array[Dictionary] = trips.duplicate(true)
	list[index] = {}
	_set_trips(list)


# Litres other haulers are on their way to pick up from `src`.
func _fetching(src: int) -> float:
	var total: float = 0.0
	for now: Dictionary in trips:
		if not now.is_empty() and (now["src"] as int) == src and not now["picked"]:
			total += _workers.config.haul_litres
	return total


# A trip from `shop` (where the ice goes) to `src` (digger index, or -1 -
# robot index) and back.
func _new_trip(src: int, shop: Vector3) -> Dictionary:
	var spot: Vector2
	var top_y: float
	var dig_y: float
	var radius: float
	if src >= 0:
		spot = _workers.bears[src]["spot"]
		top_y = _workers.bears[src]["top"]
		dig_y = _workers.bears[src]["dig_y"]
		radius = _workers.config.dig.bore_radius
	else:
		var robot: Dictionary = _robots.robots[-1 - src]
		spot = robot["spot"]
		top_y = robot["top"]
		dig_y = robot["dig_y"]
		radius = _robots.config.bore_radius
	var centre: Vector3 = _terrain.to_global(Vector3(spot.x, top_y, spot.y))
	var offset: float = GameSession.machines.config.ladder_offset if GameSession.machines != null else 0.45
	var at: Vector3 = WorkerHaul.ladder_spot(_workers.config, offset, centre, radius, shop)
	var bottom_y: float = _terrain.to_global(Vector3(spot.x, dig_y, spot.y)).y
	var top: Vector3 = Vector3(at.x, centre.y, at.y)
	var path: PackedVector3Array = route(shop, top, radius)
	return {"src": src, "shop": shop, "top": top, "bottom": Vector3(at.x, bottom_y, at.y), "path": path,
		"yaw": at.z, "t": 0.0, "carry": 0.0, "value": 0.0, "picked": false, "laddered": false}


## The walking route (world points) from `shop` to `top`, the rim of a
## bore of `radius` (trips; cheat bear_route). Reads the ice only.
func route(shop: Vector3, top: Vector3, radius: float) -> PackedVector3Array:
	if _path == null:
		_path = WorkerPath.new(_terrain, _pit, _workers.config)
	last_path_cells = 0
	var path: PackedVector3Array = _path.find(shop, top, radius + 0.4, shop.y)
	last_path_cells = _path.cells_searched
	return path


func _set_trips(list: Array[Dictionary]) -> void:
	_on_trips_applied(list)
	_on_trips_applied_remote.rpc(list)


@rpc("authority", "call_remote", "reliable")
func _on_trips_applied_remote(list: Array) -> void:
	_on_trips_applied(list)


## Every PC: store the trips (each trip's "t" is where the host is in it).
func _on_trips_applied(list: Array) -> void:
	trips.assign(list)
	trips_changed.emit()
