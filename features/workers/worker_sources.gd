class_name WorkerSources
extends RefCounted
## Where hauler bears may take ice from (Avery 2026-12-22): digger bears'
## piles, and blocks at Block Compactors whose belts don't already carry them
## to a Trading Chute or the bear shop. Also sawn blocks left on the floor
## (Avery 2026-12-21). Never from Ice Robots (they only shoot their ice to a
## hopper) nor out of hoppers (a belt or a player empties those).
## Lists the sources, where each is, and loads a hauler up at one. Owned by
## WorkerHaulers. Host only. Changes ice only through the owning systems'
## host_* calls.

enum Kind { DIGGER, BLOCKS, LOOSE }
const KIND_NAMES: PackedStringArray = ["digger", "blocks", "loose block"]
## Added to a stopped digger's litres so it is fetched first.
const FULL_FIRST: float = 1.0e6

var _workers: WorkerService = null
var _terrain: PitTerrain = null


## The bears and the pit's ice. Called by WorkerHaulers.
func setup(workers: WorkerService, terrain: PitTerrain) -> void:
	_workers = workers
	_terrain = terrain


## Litres a hauler carries per trip (Hauling Sledges: stat bear_haul).
func load_litres() -> float:
	return _workers.upgrade(StatIds.BEAR_HAUL, _workers.config.haul_litres)


## Every source worth a trip, best first, as [score, kind, index]: a digger
## that stopped because its pile is full, then the most ice. Ice other
## `trips` are already fetching doesn't count, nor do the `skipped` sources.
func options(trips: Array[Dictionary], skipped: Dictionary[Vector2i, float]) -> Array[Array]:
	var out: Array[Array] = []
	for i: int in _workers.bears.size():
		var role: int = _workers.bears[i]["role"]
		if role == WorkerService.Role.DIGGER:
			var pile: float = _workers.bears[i]["pile"]
			_consider(out, trips, Kind.DIGGER, i, pile, pile >= _workers.config.pile_litres)
	var conveyor: ConveyorService = GameSession.conveyor
	for c: int in (conveyor.compactors.size() if conveyor != null else 0):
		var id: int = conveyor.compactors[c]["id"]
		if not conveyor.blocks_ride(id):
			_consider(out, trips, Kind.BLOCKS, c, conveyor.blocks_litres(c), false)
	_consider_loose(out, trips)
	out = out.filter(func(o: Array) -> bool: return not skipped.has(Vector2i(o[1] as int, o[2] as int)))
	out.sort_custom(func(a: Array, b: Array) -> bool: return (a[0] as float) > (b[0] as float))
	return out


## True if source (`kind`, `index`) is still there.
func exists(kind: int, index: int) -> bool:
	match kind:
		Kind.DIGGER:
			return index < _workers.bears.size() and (_workers.bears[index]["role"] as int) == WorkerService.Role.DIGGER
		Kind.BLOCKS:
			return GameSession.conveyor != null and index < GameSession.conveyor.compactors.size()
	return GameSession.blocks != null and GameSession.blocks.get_block(index) != null


## Where a hauler picks up from source (`kind`, `index`) (world).
func pickup_world(kind: int, index: int) -> Vector3:
	if kind == Kind.DIGGER:
		return _workers.pickup_world(index)
	if kind == Kind.LOOSE:
		var block: IceBlock = GameSession.blocks.get_block(index)
		var box: AABB = block.bounds() if block != null else AABB()
		return _terrain.to_global(Vector3(box.get_center().x, box.position.y, box.get_center().z))
	var c: Dictionary = GameSession.conveyor.compactors[index]
	var c_yaw: float = c["yaw"]
	return (c["pos"] as Vector3) + Basis(Vector3.UP, c_yaw) * Vector3(1.3, 0.0, 0.0)


## HOST ONLY. Takes a hauler's load out of source (`kind`, `index`):
## {"carry": litres, "value": value, "rate": the ice layer's own value per
## litre, or -1 to work it out from value / carry (BUGS B-031)}.
func host_load(kind: int, index: int) -> Dictionary:
	assert(Net.is_host())
	var taken: Vector2 = Vector2.ZERO
	var rate: float = -1.0
	match kind:
		Kind.DIGGER:
			taken = _workers.host_take_pile(index, load_litres())
		Kind.BLOCKS:
			taken = GameSession.conveyor.host_take_blocks(load_litres(), index)
			if taken.x > 0.01:
				rate = GameSession.conveyor.block_layer_rate(taken.x, taken.y)
		Kind.LOOSE:
			var block: IceBlock = GameSession.blocks.get_block(index)
			rate = block.value_per_litre if block != null else -1.0
			taken = GameSession.blocks.host_take_by_bear(index)
	return {"carry": taken.x, "value": taken.y, "rate": rate}


# Adds the source if it has min_trip_litres left after other trips to it.
func _consider(out: Array[Array], trips: Array[Dictionary], kind: int, index: int, litres: float, full: bool) -> void:
	var left: float = litres - load_litres() * _fetchers(trips, kind, index)
	if left >= _workers.config.min_trip_litres:
		out.append([left + (FULL_FIRST if full else 0.0), kind, index])


# Adds each sawn block left on the floor that a hauler can carry
# (loose_block_litres, more with Hauling Sledges) and no hauler is on yet.
func _consider_loose(out: Array[Array], trips: Array[Dictionary]) -> void:
	var service: IceBlockService = GameSession.blocks
	if service == null:
		return
	var most: float = _workers.upgrade(StatIds.BEAR_HAUL, _workers.config.loose_block_litres)
	for block: IceBlock in service.blocks.values():
		if block.litres <= most and _fetchers(trips, Kind.LOOSE, block.id) == 0:
			out.append([block.litres, Kind.LOOSE, block.id])


# How many haulers are on their way to pick up from (`kind`, `index`).
func _fetchers(trips: Array[Dictionary], kind: int, index: int) -> int:
	var count: int = 0
	for now: Dictionary in trips:
		if not now.is_empty() and (now["kind"] as int) == kind and (now["index"] as int) == index and not now["picked"]:
			count += 1
	return count
