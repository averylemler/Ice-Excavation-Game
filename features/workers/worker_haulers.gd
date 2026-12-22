class_name WorkerHaulers
extends Node
## Hauler bears' trips (Avery: "the hauler bears should take ice from the
## digger bears and bring it to the bear shop"; also from Ice Robots, the
## Hopper and the Block Compactor's blocks, since machines no longer sell on
## their own, and sawn blocks left on the floor, Avery 2026-12-20). A hauler waits at its drop-off until a source holds
## min_trip_litres, walks there along a path (WorkerPaths, standing ladders
## where it can't step), picks up to haul_litres and brings it back: to the
## bear shop, or for digger and robot ice to the hopper the player picked
## (WorkerCrew.request_haul_to). Trip timing is WorkerHaul's; the host sends a
## trip when it starts, at the pickup and at the end, and every PC walks it
## the same way. Child "Haulers" of WorkerService.
## _apply_* (host) -> _on_trips_applied (every PC). Trips aren't saved: after
## loading, haulers start again from their drop-off.
## Must NOT change money except through EconomyService host_* calls.

## Every PC: a trip started, picked up or ended.
signal trips_changed()

const LOOK_SECONDS: float = 0.5
## Sources a hauler tries to find a way to before waiting for the next look.
## A source that moved this far (m) while the path was searched: search again.
const SOURCE_MOVED: float = 1.0
## A source no hauler could find a way to is left alone this long (s).
const UNREACHABLE_SECONDS: float = 10.0
## Added to a stopped source's litres so it is fetched first.
const FULL_FIRST: float = 1.0e6

## Where a trip's ice comes from.
enum Kind { DIGGER, ROBOT, HOPPER, BLOCKS, LOOSE }
const KIND_NAMES: PackedStringArray = ["digger", "robot", "hopper", "blocks", "loose block"]

## Per bear: {} (not on a trip) or {"kind": int (Kind), "index": int (bear or
## robot), "path": PackedVector3Array (world, drop-off to pickup), "climbs",
## "placed" (WorkerHaul), "hopper": int (id of the hopper it drops into, or NO_HOPPER), "t": float,
## "carry": float, "value": float, "picked": bool}.
var trips: Array[Dictionary] = []

var _workers: WorkerService = null
var _terrain: PitTerrain = null
var _robots: RobotService = null
var _look: float = 0.0  # host
var _plans: Dictionary[int, Dictionary] = {}  # host: hauler -> the trip whose path is being searched
var _unreachable: Dictionary[Vector2i, float] = {}  # host: (kind, index) -> seconds until tried again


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
		_plans.clear()
	list.resize(bears.size())
	for i: int in bears.size():
		var role: int = bears[i]["role"]
		if role != WorkerService.Role.HAULER:
			_plans.erase(i)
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
		return " waiting at %s" % _drop_name(_workers.haul_hopper(index))
	var kind: int = now["kind"]
	var carry: float = now["carry"]
	var t: float = now["t"]
	return " to %s %d, %s, carrying %.0f L, then to %s" % [KIND_NAMES[kind], (now["index"] as int) + 1,
		WorkerHaul.Leg.keys()[WorkerHaul.leg_at(_workers.config, now, t)], carry, _drop_name(now["hopper"] as int)]


# What the debug panel calls the drop-off `hopper_id`.
func _drop_name(hopper_id: int) -> String:
	return "the shop" if hopper_id == HopperNames.NO_HOPPER else GameSession.hopper.names.name_of(hopper_id)


func _process(delta: float) -> void:
	if not Net.is_host() or _terrain == null or trips.size() != _workers.bears.size():
		return
	_look -= delta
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
			if _plans.has(i):
				_apply_plan(i)
			elif look:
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


## HOST ONLY. Hauler `index` sets out for a source with min_trip_litres not
## already being fetched (first its path is searched, _apply_plan): first one that stopped because it is full (a
## digger's pile, a robot's bin), then the one with the most ice.
func _apply_start(index: int) -> void:
	var picked: int = _workers.haul_hopper(index)
	var to_hopper: bool = picked != HopperNames.NO_HOPPER
	var options: Array[Array] = []  # [score, kind, index]
	for i: int in _workers.bears.size():
		var role: int = _workers.bears[i]["role"]
		if role == WorkerService.Role.DIGGER:
			var pile: float = _workers.bears[i]["pile"]
			_consider(options, Kind.DIGGER, i, pile, pile >= _workers.config.pile_litres)
	for k: int in _robots.robots.size():
		var bin: float = _robots.robots[k]["bin"]
		_consider(options, Kind.ROBOT, k, bin, bin >= _robots.config.bin_capacity)
	var hopper: HopperService = GameSession.hopper
	for h: int in (hopper.hoppers.size() if hopper != null and not to_hopper else 0):
		if not hopper.feeds_line(h):
			var held: float = hopper.hoppers[h]["litres"]
			_consider(options, Kind.HOPPER, h, held, false)
	var conveyor: ConveyorService = GameSession.conveyor
	for c: int in (conveyor.compactors.size() if conveyor != null else 0):
		var id: int = conveyor.compactors[c]["id"]
		if not conveyor.blocks_ride(id):
			_consider(options, Kind.BLOCKS, c, conveyor.blocks_litres(c), false)
	_consider_loose(options)
	options.sort_custom(func(a: Array, b: Array) -> bool: return (a[0] as float) > (b[0] as float))
	if options.is_empty():
		return
	var kind: int = options[0][1]
	var src: int = options[0][2]
	var drop_in_hopper: bool = to_hopper and (kind == Kind.DIGGER or kind == Kind.ROBOT)
	var drop: Vector3 = _workers.drop_world(index) if drop_in_hopper else _workers.shop_world()
	var machines: MachineService = GameSession.machines
	var ladders: Array[Dictionary] = machines.ladders if machines != null else ([] as Array[Dictionary])
	var goal: Vector3 = WorkerHaulSources.pickup_world(kind, src, _workers, _robots, _terrain)
	var key: StringName = StringName("haul %d %d %d %s %s" % [index, kind, src, drop, goal])
	_plans[index] = {"key": key, "kind": kind, "index": src, "goal": goal,
		"hopper": picked if drop_in_hopper else HopperNames.NO_HOPPER}
	_workers.path_queue.request(key, drop, goal, ladders)


## HOST ONLY. Hauler `index` is waiting for its path: once it is found the
## trip starts, unless the source has gone or moved meanwhile. A source it
## can't reach is skipped for a while.
func _apply_plan(index: int) -> void:
	var plan: Dictionary = _plans[index]
	var key: StringName = plan["key"]
	var path: Dictionary = _workers.path_queue.take(key)
	if path.is_empty():
		if not _workers.path_queue.is_known(key):
			_plans.erase(index)  # forgotten (a new pit): choose again
		return
	_plans.erase(index)
	var kind: int = plan["kind"]
	var src: int = plan["index"]
	if not WorkerHaulSources.exists(kind, src, _workers, _robots) or WorkerHaulSources.pickup_world(kind, src, _workers, _robots, _terrain).distance_to(plan["goal"] as Vector3) > SOURCE_MOVED:
		return
	if not path["found"]:
		_unreachable[Vector2i(kind, src)] = UNREACHABLE_SECONDS
		return
	var list: Array[Dictionary] = trips.duplicate(true)
	list[index] = {"kind": kind, "index": src, "path": path["points"], "climbs": path["climbs"], "placed": 0,
		"hopper": plan["hopper"], "t": 0.0, "carry": 0.0, "value": 0.0, "picked": false}
	_set_trips(list)


## HOST ONLY. The hauler stands each new ladder on its way out when it gets there.
func _apply_ladders(index: int) -> void:
	var now: Dictionary = trips[index]
	var t: float = now["t"]
	var path: PackedVector3Array = now["path"]
	var out: float = WorkerHaul.path_seconds(_workers.config, path)
	var reached: int = WorkerHaul.climbs_reached(_workers.config, now, minf(t, out))
	_workers.builds.host_stand_ladders(now, reached)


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
		Kind.LOOSE:
			var block: IceBlock = GameSession.blocks.get_block(src)
			list[index]["rate"] = block.value_per_litre if block != null else -1.0
			taken = GameSession.blocks.host_take_by_bear(src)
	list[index]["carry"] = taken.x
	list[index]["value"] = taken.y
	list[index]["picked"] = true
	_set_trips(list)


## HOST ONLY. Back at the bear shop the ice is sold, or it goes into the
## trip's hopper (sold at the shop instead if the hopper is full or gone); the trip ends.
func _apply_deliver(index: int) -> void:
	var carry: float = trips[index]["carry"]
	var value: float = trips[index]["value"]
	var hopper: HopperService = GameSession.hopper
	var hopper_id: int = trips[index]["hopper"]
	var handed: bool = carry > 0.01 and hopper != null and hopper.host_add_to(hopper_id, carry, value)
	if carry > 0.01 and not handed:
		var kind: int = trips[index]["kind"]
		var rate: float = -1.0
		if kind == Kind.BLOCKS:
			rate = GameSession.conveyor.block_layer_rate(carry, value)
		elif kind == Kind.LOOSE:
			rate = trips[index].get("rate", -1.0)
		GameSession.economy.host_sell_ice(value, &"bear_haul", carry, rate)
	var list: Array[Dictionary] = trips.duplicate(true)
	list[index] = {}
	_set_trips(list)


# Adds the source to `options` if it has min_trip_litres left after other
# trips to it, scored by litres; a `full` (stopped) one goes first.
func _consider(options: Array[Array], kind: int, index: int, litres: float, full: bool) -> void:
	var left: float = litres - _fetching(kind, index)
	if left >= _workers.config.min_trip_litres and not _unreachable.has(Vector2i(kind, index)):
		options.append([left + (FULL_FIRST if full else 0.0), kind, index])


# Adds each sawn block left on the floor that a hauler can carry
# (loose_block_litres, more with Hauling Sledges) and no hauler is on yet.
func _consider_loose(options: Array[Array]) -> void:
	var service: IceBlockService = GameSession.blocks
	if service == null:
		return
	var most: float = _workers.upgrade(StatIds.BEAR_HAUL, _workers.config.loose_block_litres)
	for block: IceBlock in service.blocks.values():
		if block.litres > most or _unreachable.has(Vector2i(Kind.LOOSE, block.id)) or _fetching(Kind.LOOSE, block.id) > 0.0:
			continue
		options.append([block.litres, Kind.LOOSE, block.id])


# Litres other haulers are on their way to pick up from (`kind`, `index`).
func _fetching(kind: int, index: int) -> float:
	var total: float = 0.0
	for now: Dictionary in trips:
		if not now.is_empty() and (now["kind"] as int) == kind and (now["index"] as int) == index and not now["picked"]:
			total += _workers.upgrade(StatIds.BEAR_HAUL, _workers.config.haul_litres)
	for plan: Dictionary in _plans.values():
		if (plan["kind"] as int) == kind and (plan["index"] as int) == index:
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
