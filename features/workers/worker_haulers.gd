class_name WorkerHaulers
extends Node
## Hauler bears' trips (Avery: "the hauler bears should take ice from the
## digger bears and bring it to the bear shop"). A hauler waits until a source
## (WorkerSources: diggers, compactors with no belt to sell on, sawn blocks on
## the floor) holds min_trip_litres, walks there along a path (WorkerPaths,
## standing ladders where it can't step), picks up and brings the ice
## (WorkerRoutes) to the bear shop, to the hopper the player picked for
## digger ice (WorkerCrew.request_haul_to), or, deep in the pit, to the
## bucket lift, which sells it at the top. Then it strolls to its waiting
## spot, and the next trip starts from wherever it is, so it never jumps
## (BUGS B-047). Timing is WorkerHaul's; the host sends a trip when it
## starts, at the pickup and at the end, and every PC walks it the same way.
## Child "Haulers" of WorkerService. _apply_* (host) -> _on_trips_applied
## (every PC). Trips aren't saved: after loading, haulers start again from
## their drop-off.
## Must NOT change money except through EconomyService host_* calls.

## Every PC: a trip started, picked up or ended.
signal trips_changed()

const LOOK_SECONDS: float = 0.5
## Sources a hauler tries to find a way to before waiting for the next look.
const MAX_TRIES: int = 3
## A source no hauler could find a way to is left alone this long (s).
const UNREACHABLE_SECONDS: float = 10.0

## Per bear: {} (not on a trip) or {"kind": int (WorkerSources.Kind), "index":
## int (bear, compactor or block), "out" and "home": walks (WorkerRoutes),
## "hopper": int (id of the hopper it drops into, or NO_HOPPER), "lift": bool
## (into the bucket), "t": float, "carry", "value", "rate": float, "picked": bool}.
var trips: Array[Dictionary] = []
## Per bear, between trips: {"at": Vector3 (where it handed its ice in), "to":
## Vector3 (where it waits), "drop": Vector3 (the drop-off it stands by, INF
## at the bucket), "t": float}, or {} (at its drop-off's waiting spot).
var rests: Array[Dictionary] = []

var _workers: WorkerService = null
var _sources: WorkerSources = WorkerSources.new()
var _routes: WorkerRoutes = WorkerRoutes.new()
var _look: float = 0.0  # host
var _unreachable: Dictionary[Vector2i, float] = {}  # host: (kind, index) -> seconds until tried again


## The service and the ice haulers work in. Called by WorkerService.
func setup(workers: WorkerService, terrain: PitTerrain) -> void:
	_workers = workers
	_sources.setup(workers, terrain)
	_routes.setup(workers)


## Bear `index`'s trip, or {} (views).
func trip(index: int) -> Dictionary:
	return trips[index] if index < trips.size() else {}


## Where hauler `index` rests between trips (see `rests`; never {}).
func rest(index: int) -> Dictionary:
	if index < rests.size() and not rests[index].is_empty():
		return rests[index]
	var drop: Vector3 = _workers.drop_world(index)
	var spot: Vector3 = _wait_spot(index, drop)
	return {"at": spot, "to": spot, "drop": drop, "t": 0.0}


# Where hauler `index` waits beside drop-off `drop`, out of the others' way.
func _wait_spot(index: int, drop: Vector3) -> Vector3:
	return drop + Vector3(1.0 + index * 0.9, 0.0, 0.6)


## Every PC, when the bear list changed (WorkerService). The host drops the
## trips of bears that aren't haulers any more, or all of them if a bear
## left (the list shifted).
func on_bears_changed() -> void:
	var bears: Array[Dictionary] = _workers.bears
	if not Net.is_host():
		trips.resize(bears.size())
		rests.resize(bears.size())
		return
	var list: Array[Dictionary] = trips.duplicate(true)
	var waits: Array[Dictionary] = rests.duplicate(true)
	var changed: bool = list.size() > bears.size()
	if changed:
		list.clear()
		waits.clear()
	list.resize(bears.size())
	waits.resize(bears.size())
	for i: int in bears.size():
		var role: int = bears[i]["role"]
		if role != WorkerService.Role.HAULER and not (list[i].is_empty() and waits[i].is_empty()):
			list[i] = {}
			waits[i] = {}
			changed = true
	if changed:
		_set_trips(list, waits)
	else:
		trips = list
		rests = waits


## One line for the "Bear workers" debug panel.
func debug_line(index: int) -> String:
	var role: int = _workers.bears[index]["role"]
	if role != WorkerService.Role.HAULER:
		return ""
	var now: Dictionary = trip(index)
	if now.is_empty():
		return " waiting at %s" % ("the bucket lift" if (rest(index)["drop"] as Vector3) == Vector3.INF
			else _drop_name(_workers.haul_hopper(index)))
	var kind: int = now["kind"]
	var carry: float = now["carry"]
	var t: float = now["t"]
	return " to %s %d, %s, carrying %.0f L, then to %s" % [WorkerSources.KIND_NAMES[kind], (now["index"] as int) + 1,
		WorkerHaul.Leg.keys()[WorkerHaul.leg_at(_workers.config, now, t)], carry,
		"the bucket lift" if now["lift"] else _drop_name(now["hopper"] as int)]


# What the debug panel calls the drop-off `hopper_id`.
func _drop_name(hopper_id: int) -> String:
	return "the shop" if hopper_id == HopperNames.NO_HOPPER else GameSession.hopper.names.name_of(hopper_id)


func _process(delta: float) -> void:
	if not Net.is_host() or _workers == null or trips.size() != _workers.bears.size():
		return
	_look -= delta
	_routes.tick(delta)
	for key: Vector2i in _unreachable.keys():
		_unreachable[key] -= delta
		if _unreachable[key] <= 0.0:
			_unreachable.erase(key)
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
			if rests[i].is_empty():  # from now on it only moves by walking
				var waits: Array[Dictionary] = rests.duplicate(true)
				waits[i] = rest(i)
				_set_trips(trips, waits)
			rests[i]["t"] = (rests[i]["t"] as float) + delta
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


## HOST ONLY. Hauler `index` sets out for the best source (WorkerSources)
## from where it is resting. A source it can't reach through open air
## (WorkerPaths) is skipped this time.
func _apply_start(index: int) -> void:
	var picked: int = _workers.haul_hopper(index)
	var resting: Dictionary = rest(index)
	var from: Vector3 = WorkerHaul.rest_at(_workers.config, resting, resting["t"] as float)
	for option: Array in _sources.options(trips, _unreachable).slice(0, MAX_TRIES):
		var kind: int = option[1]
		var src: int = option[2]
		var source: Vector2i = Vector2i(kind, src)
		var into: int = picked if kind == WorkerSources.Kind.DIGGER else HopperNames.NO_HOPPER
		var to_shop: bool = into == HopperNames.NO_HOPPER
		var drop: Vector3 = _workers.shop_world() if to_shop else _workers.drop_world(index)
		var pickup: Vector3 = _sources.pickup_world(kind, src)
		var at_drop: bool = (resting["drop"] as Vector3).is_equal_approx(drop)
		var way: Dictionary = _routes.plan(index, source, from, pickup, drop, at_drop, to_shop)
		if way.is_empty() and not at_drop:  # cut off where it stands: start over from the drop-off
			way = _routes.plan(index, source, _wait_spot(index, drop), pickup, drop, true, to_shop)
		if way.is_empty():
			_unreachable[source] = UNREACHABLE_SECONDS
			continue
		var list: Array[Dictionary] = trips.duplicate(true)
		list[index] = {"kind": kind, "index": src, "hopper": into, "t": 0.0, "carry": 0.0, "value": 0.0, "rate": -1.0, "picked": false}
		list[index].merge(way)
		_set_trips(list, rests)
		return


## HOST ONLY. The hauler stands each new ladder on its way when it gets there.
func _apply_ladders(index: int) -> void:
	var now: Dictionary = trips[index]
	var t: float = now["t"]
	var out: Dictionary = now["out"]
	_workers.builds.host_stand_ladders(out, WorkerHaul.climbs_reached(_workers.config, out, t))
	var home: Dictionary = now["home"]
	var home_t: float = t - WorkerHaul.out_seconds(_workers.config, now) - _workers.config.pickup_seconds
	if home_t > 0.0:
		_workers.builds.host_stand_ladders(home, WorkerHaul.climbs_reached(_workers.config, home, home_t))


## HOST ONLY. The hauler loads up at the source.
func _apply_pickup(index: int) -> void:
	var list: Array[Dictionary] = trips.duplicate(true)
	list[index].merge(_sources.host_load(list[index]["kind"] as int, list[index]["index"] as int), true)
	list[index]["picked"] = true
	_set_trips(list, rests)


## HOST ONLY. The hauler hands its ice in: tipped into the bucket (it waits
## while the bucket is away, and for another one if it can't all fit), sold
## at the bear shop, or into the trip's hopper (sold instead if that is full
## or gone). Then the trip ends and it strolls to its waiting spot.
func _apply_deliver(index: int) -> void:
	var now: Dictionary = trips[index]
	var carry: float = now["carry"]
	var value: float = now["value"]
	var rate: float = now["rate"]
	var list: Array[Dictionary] = trips.duplicate(true)
	if now["lift"] and carry > 0.01:
		var tipped: float = GameSession.machines.host_load_bucket(carry, value, rate)
		if tipped <= 0.0:
			return
		if carry - tipped > 0.01:
			list[index]["carry"] = carry - tipped
			list[index]["value"] = value * (carry - tipped) / carry
			_set_trips(list, rests)
			return
	elif carry > 0.01:
		var hopper: HopperService = GameSession.hopper
		if hopper == null or not hopper.host_add_to(now["hopper"] as int, carry, value):
			GameSession.economy.host_sell_ice(value, &"bear_haul", carry, rate)
	var path: PackedVector3Array = now["home"]["path"]
	var end: Vector3 = path[path.size() - 1]
	var waits: Array[Dictionary] = rests.duplicate(true)
	waits[index] = {"at": end, "to": end if now["lift"] else _wait_spot(index, end),
		"drop": Vector3.INF if now["lift"] else end, "t": 0.0}
	list[index] = {}
	_set_trips(list, waits)


func _set_trips(list: Array[Dictionary], waits: Array[Dictionary]) -> void:
	_on_trips_applied(list, waits)
	_on_trips_applied_remote.rpc(list, waits)


@rpc("authority", "call_remote", "reliable")
func _on_trips_applied_remote(list: Array, waits: Array) -> void:
	_on_trips_applied(list, waits)


## Every PC: store the trips and rests (each one's "t" is where the host is in it).
func _on_trips_applied(list: Array, waits: Array) -> void:
	trips.assign(list)
	rests.assign(waits)
	trips_changed.emit()
