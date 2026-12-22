class_name WorkerService
extends WorkerCrew
## Host authority for bear workers hired from Bearville (Avery). Hiring,
## wages, roles and the bear list are in WorkerCrew (the base class); this is
## the work. Right-click a bear to give it a role:
## - DIGGER: digs a staircase of ladders (WorkerStairs) at the spot a player
##   marked (WorkerMarks) or the nearest free sector; its ice piles up for
##   haulers or it carries it itself; it braces deep ice roofs with a beam.
## - HAULER: carries ice from diggers and compactors (WorkerHaulers).
## - OPERATOR: runs the conveyor line: blocks sell for more.
## - ARTIST: carves clear ice into sculptures (WorkerArtist). IDLE bears wait at camp.
## request_* -> _apply_* (host) -> _on_bears_applied (every PC). Saved as
## section "workers", reset by a new pit (bears go back to IDLE).
## Must NOT change money except through EconomyService host_* calls.

## Spots players marked for diggers (child node "Marks").
var marks: WorkerMarks = WorkerMarks.new()
## Hauler trips (child node "Haulers").
var haulers: WorkerHaulers = WorkerHaulers.new()
## How bears find their way (host).
var paths: WorkerPaths = WorkerPaths.new()
## Searches paths a little each frame (host).
var path_queue: WorkerPathQueue = WorkerPathQueue.new()
## Ladders and beams bears stand (host).
var builds: WorkerBuilds = WorkerBuilds.new()
## Diggers digging out finds (child node "Diggers").
var diggers: WorkerDiggers = WorkerDiggers.new()

## The bear artist and its sculptures (child node "Artist").
var artist: WorkerArtist = WorkerArtist.new()

## Where diggers wave at camp after digging out a find (world, in front of
## the job board; set by the level). INF: beside the bear shop.
var wave_at: Vector3 = Vector3.INF

var _terrain: PitTerrain = null
var _pit: PitConfig = null
var _robots: RobotService = null
var _hopper: HopperService = null
var _conveyor: ConveyorService = null
var _shop: Node3D = null
var _clock: DayNightService = null
var _progress: Array[float] = []  # host, per bear


func _ready() -> void:
	marks.name = "Marks"
	add_child(marks)
	haulers.name = "Haulers"
	add_child(haulers)
	diggers.name = "Diggers"
	add_child(diggers)
	artist.name = "Artist"
	add_child(artist)
	marks.mark_added.connect(_on_mark_added)


## The pit and the machines bears work with, and the bear shop haulers
## carry ice to. Called by the level.
func setup(terrain: PitTerrain, pit: PitConfig, robots: RobotService, hopper: HopperService, conveyor: ConveyorService,
		line_machines: LineMachineService, shop: Node3D) -> void:
	_terrain = terrain
	_pit = pit
	_robots = robots
	_hopper = hopper
	_conveyor = conveyor
	_shop = shop
	day_left = config.day_seconds
	paths.setup(config, terrain, pit)
	path_queue.setup(paths)
	builds.setup(self, terrain)
	marks.setup(self, terrain, pit, robots)
	haulers.setup(self, terrain)
	diggers.setup(self, terrain, pit)
	var middle: Vector2 = PitOutline.centre(pit)
	artist.setup(self, line_machines, terrain.to_global(Vector3(middle.x, terrain.surface_y(), middle.y)))


## Where hauler bears hand their ice in: in front of the bear shop (world).
func shop_world() -> Vector3:
	if _shop == null:
		return Vector3.ZERO
	return _shop.global_position + _shop.global_basis.z * 1.4


## Where a hauler picks up digger `index`'s pile (world): beside it.
func pickup_world(index: int) -> Vector3:
	var at: Vector3 = diggers.work_world(index)
	return at if at != Vector3.INF else dig_world(index)


## Where hauler `index` hands in digger ice (world): beside the
## hopper the player picked for it, else at the bear shop.
func drop_world(index: int) -> Vector3:
	var at: int = _hopper.index_of(haul_hopper(index))
	return _hopper.front_world(at) if at >= 0 else shop_world()


## Id of the hopper hauler `index` hands its ice to, or HopperNames.NO_HOPPER
## for the bear shop (also when its hopper is gone).
func haul_hopper(index: int) -> int:
	var id: int = bears[index]["hopper_id"]
	return id if _hopper.index_of(id) >= 0 else HopperNames.NO_HOPPER


## The pit's ice (views, haulers).
func terrain() -> PitTerrain:
	return _terrain


## World position of bear `index`'s dig spot (the bottom of the stage of
## its staircase it is digging). Every PC.
func dig_world(index: int) -> Vector3:
	var centre: Vector2 = bears[index]["spot"]
	var top: float = bears[index]["top"]
	var dig_y: float = bears[index]["dig_y"]
	var spot: Vector2 = WorkerStairs.spot_at(config, centre, top, dig_y)
	return _terrain.to_global(Vector3(spot.x, dig_y, spot.y))


func _process(delta: float) -> void:
	_follow_clock()
	if not Net.is_host() or _terrain == null or bears.is_empty():
		return
	path_queue.step(config.path_ms_per_frame)
	if _clock != null:
		day_left = _clock.seconds_to_sunrise()  # paid in _on_sunrise
	else:
		day_left -= delta
		if day_left <= 0.0:
			day_left = config.day_seconds
			_apply_pay_day()
	for i: int in bears.size():
		var unpaid: bool = bears[i]["unpaid"]
		if unpaid:
			continue
		if _role_of(i) == Role.DIGGER and not diggers.host_tick(i, delta):
			_apply_dig(i, delta)


# Pay day is sunrise once the level has a day and night clock (Avery: a
# day is 12 minutes of day and 12 of night); without one, every day_seconds.
func _follow_clock() -> void:
	if _clock == null and GameSession.day_night != null:
		_clock = GameSession.day_night
		_clock.day_started.connect(_on_sunrise)


func _on_sunrise(_day: int, fresh: bool) -> void:
	if fresh and Net.is_host() and _terrain != null and not bears.is_empty():
		_apply_pay_day()


## Every PC, when a new pit is built: every bear back to IDLE at camp.
func reset_for_new_pit() -> void:
	var list: Array[Dictionary] = []
	for bear: Dictionary in bears:
		list.append(_bear(Role.IDLE, _int(bear, "outfit")))
	_on_bears_applied(list)
	marks.reset_for_new_pit()
	path_queue.clear()
	artist.reset_for_new_pit()


## Save / late-join data.
func get_snapshot() -> Dictionary:
	return {"bears": bears.duplicate(true), "day_left": day_left, "marks": marks.get_snapshot(),
		"diggers": diggers.get_snapshot(), "artist": artist.get_snapshot()}


## Restores get_snapshot() data (older saves lack the newer bear keys).
func load_snapshot(data: Dictionary) -> void:
	day_left = data.get("day_left", config.day_seconds)
	var list: Array[Dictionary] = []
	var saved: Array = data.get("bears", [])
	for entry: Dictionary in saved:
		var bear: Dictionary = _bear(_int(entry, "role"), _int(entry, "outfit"))
		bear.merge(entry, true)
		if bear.get("to_hopper", false):
			bear["hopper_id"] = 1  # older saves: "the hopper" was always the first one
		bear.erase("to_hopper")
		list.append(bear)
	_on_bears_applied(list)
	var saved_marks: Array = data.get("marks", [])
	marks.load_snapshot(saved_marks)
	var saved_jobs: Array = data.get("diggers", [])
	diggers.load_snapshot(saved_jobs)
	var saved_art: Dictionary = data.get("artist", {})
	artist.load_snapshot(saved_art)


## Lines for the debug overlay's "Bear workers" panel.
func debug_lines() -> PackedStringArray:
	return WorkerDebug.lines(self)


## HOST ONLY. Digger `index` works for `delta` seconds; a bite when enough is
## done. It digs a staircase of ladders (WorkerStairs) around its spot, and
## stands a ladder in each stage it finishes. Over open air (a player dug
## under it, or it broke into a tunnel) it climbs down to the floor first.
## Its ice piles up for the haulers (it waits on a full pile), or it carries
## it itself when no hauler works. A finished digger moves on to the next
## marked spot.
func _apply_dig(index: int, delta: float) -> void:
	var bear: Dictionary = bears[index]
	var done: bool = bear["done"]
	if done:
		if marks.count() > 0:
			var list: Array[Dictionary] = bears.duplicate(true)
			_start_bore(list[index], index)
			_set_bears(list)
		return
	var dig: AutomationConfig = config.dig
	var centre: Vector2 = bear["spot"]
	var top: float = bear["top"]
	var dig_y: float = bear["dig_y"]
	var landed: float = WorkerStairs.settle(config, _terrain, _pit, WorkerStairs.spot_at(config, centre, top, dig_y), dig_y)
	if landed != dig_y:
		var fell: Array[Dictionary] = bears.duplicate(true)
		fell[index]["dig_y"] = landed
		fell[index]["done"] = landed - dig.bite_depth * 2.0 < RobotBore.bottom_y(_pit, dig)
		_set_bears(fell)
		return
	if pile_full(index):
		return
	var layer: PitLayer = _pit.layers[_terrain.layer_index_at(dig_y - dig.bite_depth * 0.5)]
	_progress[index] += RobotBore.rate(dig, layer.value_multiplier) * delta * upgrade(StatIds.BEAR_DIG_SPEED, 1.0)
	if _progress[index] < RobotBore.bite_litres(dig):
		return
	_progress[index] = 0.0
	var spot: Vector2 = WorkerStairs.spot_at(config, centre, top, dig_y)
	var braced: bool = bear["beam"] or builds.host_brace(_terrain.to_global(Vector3(spot.x, top, spot.y)))  # before the bite opens the roof
	var result: IceCarveResult = GameSession.ice.host_machine_carve(WorkerStairs.bite_op(dig, spot, dig_y))
	var list: Array[Dictionary] = bears.duplicate(true)
	var now: Dictionary = list[index]
	_apply_bite_ice(now, result.total_litres(), result.value_litres)
	var new_y: float = dig_y - dig.bite_depth
	var stage: int = WorkerStairs.stage_at(config, top, dig_y)
	if WorkerStairs.stage_at(config, top, new_y) > stage:
		builds.host_stair_ladder(centre, top, stage, new_y)
	now["dig_y"] = new_y
	now["done"] = new_y - dig.bite_depth * 2.0 < RobotBore.bottom_y(_pit, dig)
	now["beam"] = braced
	_set_bears(list)


# Host: points `bear` (digger `index`) at the next marked spot, or the
# nearest free sector. False if there is neither.
func _start_bore(bear: Dictionary, index: int) -> bool:
	var mark: Vector3 = marks.host_take()
	if mark == Vector3.INF:
		var spot: Vector2 = _pick_sector(index)
		if spot == Vector2.INF:
			return false
		bear["spot"] = spot
		bear["top"] = RobotBore.start_y(_terrain, spot)
		bear["marked"] = false
	else:
		bear["spot"] = Vector2(mark.x, mark.z)
		bear["top"] = mark.y
		bear["marked"] = true
	bear["dig_y"] = bear["top"]
	bear["done"] = false
	bear["beam"] = false
	return true


# Host: a new mark went up. A digger working an automatic sector (or done)
# moves there now; otherwise the mark waits for the next digger.
func _on_mark_added() -> void:
	for i: int in bears.size():
		if _role_of(i) == Role.DIGGER and (not bears[i]["marked"] or bears[i]["done"]):
			diggers.host_drop(i)
			var list: Array[Dictionary] = bears.duplicate(true)
			_start_bore(list[i], i)
			_set_bears(list)
			return


# Nearest free sector to the camp for bear `index` (WorkerSectors), clear of
# robots and other diggers. Vector2.INF if none.
func _pick_sector(index: int) -> Vector2:
	var others: Array[Vector2] = []
	for robot: Dictionary in _robots.robots:
		others.append(robot["spot"])
	for i: int in bears.size():
		if i != index and _role_of(i) == Role.DIGGER:
			others.append(bears[i]["spot"])
	others.append_array(marks.spots())
	return WorkerSectors.nearest_free(_pit, config.dig, _terrain, others, config.sector_step)


func _after_bears_applied() -> void:
	_progress.resize(bears.size())
	if _conveyor != null:
		_conveyor.extra_multiplier = config.operator_bonus * mini(count_role(Role.OPERATOR), config.max_operators)
	haulers.on_bears_changed()
	diggers.on_bears_changed()
