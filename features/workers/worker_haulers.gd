class_name WorkerHaulers
extends Node
## Hauler bears' trips (Avery: "the hauler bears should take ice from the
## digger bears and bring it to the bear shop"; also from Ice Robots, the
## Hopper and the Block Compactor's blocks, since machines no longer sell on
## their own). A hauler waits at its drop-off until a source holds
## min_trip_litres, walks there along a path (WorkerPaths, standing ladders
## where it can't step), picks up to haul_litres and brings it back: to the
## bear shop, or for digger and robot ice to the hopper if the player set it
## (WorkerCrew.request_haul_to). Trip timing is WorkerHaul's; the host sends a
## trip when it starts, at the pickup and at the end, and every PC walks it
## the same way. Child "Haulers" of WorkerService.
## _apply_* (host) -> _on_trips_applied (every PC). Trips aren't saved: after
## loading, haulers start again from their drop-off.
## Must NOT change money except through EconomyService host_* calls.

## Every PC: a trip started, picked up or ended.
signal trips_changed()

const LOOK_SECONDS: float = 0.5

## Where a trip's ice comes from.
enum Kind { DIGGER, ROBOT, HOPPER, BLOCKS }
const KIND_NAMES: PackedStringArray = ["digger", "robot", "hopper", "blocks"]

## Per bear: {} (not on a trip) or {"kind": int (Kind), "index": int (bear or
## robot), "path": PackedVector3Array (world, drop-off to pickup), "climbs",
## "placed" (WorkerHaul), "hopper": bool (drops into the hopper), "t": float,
## "carry": float, "value": float, "picked": bool}.
var trips: Array[Dictionary] = []

var _workers: WorkerService = null
var _terrain: PitTerrain = null
var _robots: RobotService = null
var _look: float = 0.0  # host


## The service, ice and robots haulers fetch from. Called by WorkerService.
func setup(workers: WorkerService, terrain: PitTerrain, robots: RobotService) -> void:
	_workers = workers
	_terrain = terrain
	_robots = robots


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
	var kind: int = now["kind"]
	var carry: float = now["carry"]
	var t: float = now["t"]
	return " to %s %d, %s, carrying %.0f L" % [KIND_NAMES[kind], (now["index"] as int) + 1,
		WorkerHaul.Leg.keys()[WorkerHaul.leg_at(_workers.config, now, t)], carry]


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
		_apply_ladders(i)
		var leg: int = WorkerHaul.leg_at(_workers.config, trips[i], t)
		if leg >= WorkerHaul.Leg.BACK and not trips[i]["picked"]:
			_apply_pickup(i)
		if leg == WorkerHaul.Leg.DONE:
			_apply_deliver(i)


## HOST ONLY. Hauler `index` sets out for the source with the most ice not
## already being fetched, if one has min_trip_litres.
func _apply_start(index: int) -> void:
	var best: Array = [-1, 0, _workers.config.min_trip_litres - 0.01]  # kind, index, litres
	var to_hopper: bool = _workers.hauls_to_hopper(index)
	for i: int in _workers.bears.size():
		var role: int = _workers.bears[i]["role"]
		if role == WorkerService.Role.DIGGER:
			var pile: float = _workers.bears[i]["pile"]
			_consider(best, Kind.DIGGER, i, pile)
	for k: int in _robots.robots.size():
		var bin: float = _robots.robots[k]["bin"]
		_consider(best, Kind.ROBOT, k, bin)
	var hopper: HopperService = GameSession.hopper
	for h: int in (hopper.hoppers.size() if hopper != null and not to_hopper else 0):
		if not hopper.feeds_line(h):
			var held: float = hopper.hoppers[h]["litres"]
			_consider(best, Kind.HOPPER, h, held)
	var conveyor: ConveyorService = GameSession.conveyor
	for c: int in (conveyor.compactors.size() if conveyor != null else 0):
		var id: int = conveyor.compactors[c]["id"]
		if not conveyor.blocks_ride(id):
			_consider(best, Kind.BLOCKS, c, conveyor.blocks_litres(c))
	var kind: int = best[0]
	var src: int = best[1]
	if kind < 0:
		return
	var drop_in_hopper: bool = to_hopper and (kind == Kind.DIGGER or kind == Kind.ROBOT)
	var drop: Vector3 = _workers.drop_world(index) if drop_in_hopper else _workers.shop_world()
	var machines: MachineService = GameSession.machines
	var ladders: Array[Dictionary] = machines.ladders if machines != null else ([] as Array[Dictionary])
	var path: Dictionary = _workers.paths.find(drop, _pickup_world(kind, src), ladders)
	var list: Array[Dictionary] = trips.duplicate(true)
	list[index] = {"kind": kind, "index": src, "path": path["points"], "climbs": path["climbs"], "placed": 0,
		"hopper": drop_in_hopper, "t": 0.0, "carry": 0.0, "value": 0.0, "picked": false}
	_set_trips(list)


## HOST ONLY. The hauler stands each new ladder on its way out when it gets there.
func _apply_ladders(index: int) -> void:
	var now: Dictionary = trips[index]
	var t: float = now["t"]
	var path: PackedVector3Array = now["path"]
	var out: float = WorkerHaul.path_seconds(_workers.config, path)
	var reached: int = WorkerHaul.climbs_reached(_workers.config, now, minf(t, out))
	var climbs: Array = now["climbs"]
	while (now["placed"] as int) < reached:
		var climb: Dictionary = climbs[now["placed"]]
		now["placed"] = (now["placed"] as int) + 1
		var foot: Vector3 = climb["foot"]
		var yaw: float = climb["yaw"]
		var height: float = climb["height"]
		if climb["new"] and GameSession.machines != null:
			GameSession.machines.host_place_bear_ladder(foot, yaw, height)


## HOST ONLY. The hauler loads up at the source.
func _apply_pickup(index: int) -> void:
	var list: Array[Dictionary] = trips.duplicate(true)
	var kind: int = list[index]["kind"]
	var src: int = list[index]["index"]
	var amount: float = _workers.upgrade(StatIds.BEAR_HAUL, _workers.config.haul_litres)
	var taken: Vector2 = Vector2.ZERO
	match kind:
		Kind.DIGGER:
			taken = _workers.host_take_pile(src, amount)
		Kind.ROBOT:
			taken = _robots.host_take_from_bin(src, amount)
		Kind.HOPPER:
			taken = GameSession.hopper.host_take(amount, src)
		Kind.BLOCKS:
			taken = GameSession.conveyor.host_take_blocks(amount, src)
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
	var to_hopper: bool = trips[index]["hopper"]
	var handed: bool = carry > 0.01 and to_hopper and hopper != null and hopper.placed \
			and hopper.host_add(carry, value, hopper.pos)
	if carry > 0.01 and not handed:
		var blocks: bool = (trips[index]["kind"] as int) == Kind.BLOCKS
		GameSession.economy.host_sell_ice(value, &"bear_haul", carry,
			GameSession.conveyor.block_layer_rate(carry, value) if blocks else -1.0)
	var list: Array[Dictionary] = trips.duplicate(true)
	list[index] = {}
	_set_trips(list)


# Keeps the source with the most litres left after other trips to it.
func _consider(best: Array, kind: int, index: int, litres: float) -> void:
	var left: float = litres - _fetching(kind, index)
	if left > (best[2] as float):
		best[0] = kind
		best[1] = index
		best[2] = left


# Where a hauler picks up from source (`kind`, `index`) (world).
func _pickup_world(kind: int, index: int) -> Vector3:
	match kind:
		Kind.DIGGER:
			return _workers.pickup_world(index)
		Kind.ROBOT:
			return _robots.robot_world(index)
		Kind.HOPPER:
			var h: Dictionary = GameSession.hopper.hoppers[index]
			var h_yaw: float = h["yaw"]
			return (h["pos"] as Vector3) + Basis(Vector3.UP, h_yaw) * Vector3(0.0, 0.0, 1.4)
	var c: Dictionary = GameSession.conveyor.compactors[index]
	var c_yaw: float = c["yaw"]
	return (c["pos"] as Vector3) + Basis(Vector3.UP, c_yaw) * Vector3(1.3, 0.0, 0.0)


# Litres other haulers are on their way to pick up from (`kind`, `index`).
func _fetching(kind: int, index: int) -> float:
	var total: float = 0.0
	for now: Dictionary in trips:
		if not now.is_empty() and (now["kind"] as int) == kind and (now["index"] as int) == index and not now["picked"]:
			total += _workers.upgrade(StatIds.BEAR_HAUL, _workers.config.haul_litres)
	return total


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
