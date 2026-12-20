class_name WorkerService
extends WorkerCrew
## Host authority for bear workers hired from Bearville (Avery). Hiring,
## wages, roles and the bear list are in WorkerCrew (the base class); this is
## the work. Right-click a bear to give it a role:
## - DIGGER: bores the spot a player marked (right-click the ice, WorkerMarks)
##   or else the nearest free sector, like an Ice Robot (slower, wider, the
##   same ice shell around finds). With a hauler at work its ice piles up
##   beside it; without one it carries it to the hopper or the store itself.
##   Where its bore opens under a deep ice roof it stands a support beam.
## - HAULER: walks to the digger (or robot) with the most ice, climbs down
##   (standing a ladder when the bore is too deep to step into) and carries
##   the ice to the bear shop (WorkerHaulers).
## - OPERATOR: runs the conveyor line: blocks sell for more.
## - ARTIST: coming later. IDLE bears wait at camp.
## request_* -> _apply_* (host) -> _on_bears_applied (every PC). Saved as
## section "workers", reset by a new pit (bears go back to IDLE).
## Must NOT change money except through EconomyService host_* calls.

## Spots players marked for diggers (child node "Marks").
var marks: WorkerMarks = WorkerMarks.new()
## Hauler trips (child node "Haulers").
var haulers: WorkerHaulers = WorkerHaulers.new()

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
	marks.mark_added.connect(_on_mark_added)


## The pit and the machines bears work with, and the bear shop haulers
## carry ice to. Called by the level.
func setup(terrain: PitTerrain, pit: PitConfig, robots: RobotService, hopper: HopperService, conveyor: ConveyorService,
		shop: Node3D) -> void:
	_terrain = terrain
	_pit = pit
	_robots = robots
	_hopper = hopper
	_conveyor = conveyor
	_shop = shop
	day_left = config.day_seconds
	marks.setup(self, terrain, pit, robots)
	haulers.setup(self, terrain, robots, pit)


## Where hauler bears hand their ice in: in front of the bear shop (world).
func shop_world() -> Vector3:
	if _shop == null:
		return Vector3.ZERO
	return _shop.global_position + _shop.global_basis.z * 1.4


## Height (world) of the ground a walking bear stands on at `point`'s x, z:
## `deck_y` on the camp deck, else the first ice below the sky. Every PC.
func ground_y(point: Vector3, deck_y: float) -> float:
	var local: Vector3 = _terrain.to_local(point)
	var spot: Vector2 = Vector2(local.x, local.z)
	if _pit.camp_rect().has_point(spot):
		return deck_y
	return _terrain.to_global(Vector3(spot.x, RobotBore.start_y(_terrain, spot), spot.y)).y


## Where hauler `index` hands in its ice (world): beside the hopper if it
## was told to and the hopper is placed, else in front of the bear shop.
func drop_world(index: int) -> Vector3:
	var to_hopper: bool = bears[index]["to_hopper"]
	if to_hopper and _hopper.placed:
		return _hopper.pos + Vector3(1.6, 0.0, 1.2)
	return shop_world()


## True if hauler `index` hands its ice to the hopper (it is placed).
func hauls_to_hopper(index: int) -> bool:
	var to_hopper: bool = bears[index]["to_hopper"]
	return to_hopper and _hopper.placed


## The pit's ice (views, haulers).
func terrain() -> PitTerrain:
	return _terrain


## HOST ONLY: a hauler picks up to `amount` litres from digger `index`'s
## pile. Returns (litres, value).
func host_take_pile(index: int, amount: float) -> Vector2:
	assert(Net.is_host())
	if index < 0 or index >= bears.size() or _role_of(index) != Role.DIGGER:
		return Vector2.ZERO
	return _apply_take_pile(index, amount)


## World position of bear `index`'s dig spot (the bottom of its bore). Every PC.
func dig_world(index: int) -> Vector3:
	var spot: Vector2 = bears[index]["spot"]
	var dig_y: float = bears[index]["dig_y"]
	return _terrain.to_global(Vector3(spot.x, dig_y, spot.y))


func _process(delta: float) -> void:
	_follow_clock()
	if not Net.is_host() or _terrain == null or bears.is_empty():
		return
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
		if _role_of(i) == Role.DIGGER:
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


## Save / late-join data.
func get_snapshot() -> Dictionary:
	return {"bears": bears.duplicate(true), "day_left": day_left, "marks": marks.get_snapshot()}


## Restores get_snapshot() data (older saves lack the newer bear keys).
func load_snapshot(data: Dictionary) -> void:
	day_left = data.get("day_left", config.day_seconds)
	var list: Array[Dictionary] = []
	var saved: Array = data.get("bears", [])
	for entry: Dictionary in saved:
		var bear: Dictionary = _bear(_int(entry, "role"), _int(entry, "outfit"))
		bear.merge(entry, true)
		list.append(bear)
	_on_bears_applied(list)
	var saved_marks: Array = data.get("marks", [])
	marks.load_snapshot(saved_marks)


## Lines for the debug overlay's "Bear workers" panel.
func debug_lines() -> PackedStringArray:
	var lines: PackedStringArray = PackedStringArray(["bears %d / %d, next hire %s, pay day in %.0f s ($%d)" % [
		bears.size(), config.max_bears, Format.money(next_cost()), day_left, config.daily_fee * bears.size()],
		"igloos in Bearville %d / %d needed to hire" % [igloos_built(), config.igloos_needed]])
	for i: int in bears.size():
		var bear: Dictionary = bears[i]
		var unpaid: bool = bear["unpaid"]
		var dig_y: float = bear["dig_y"]
		var pile: float = bear["pile"]
		lines.append("#%d %s%s%s" % [i, ROLE_NAMES[_int(bear, "role")], " UNPAID" if unpaid else "",
			(" %.1f m deep, pile %.0f L%s%s" % [_terrain.surface_y() - dig_y, pile, " (marked)" if bear["marked"] else "",
				" beam" if bear["beam"] else ""]) if _int(bear, "role") == Role.DIGGER else haulers.debug_line(i)])
	lines.append(marks.debug_line())
	return lines


## HOST ONLY. Digger `index` works for `delta` seconds; a bite when enough is
## done. Its ice piles up for the haulers (it waits on a full pile), or it
## carries it itself when no hauler works. A finished digger moves on to the
## next marked spot.
func _apply_dig(index: int, delta: float) -> void:
	var bear: Dictionary = bears[index]
	var done: bool = bear["done"]
	if done:
		if marks.count() > 0:
			var list: Array[Dictionary] = bears.duplicate(true)
			_start_bore(list[index], index)
			_set_bears(list)
		return
	var hauled: bool = count_working(Role.HAULER) > 0
	var pile: float = bear["pile"]
	if hauled and pile >= config.pile_litres:
		return
	var dig: AutomationConfig = config.dig
	var dig_y: float = bear["dig_y"]
	var layer: PitLayer = _pit.layers[_terrain.layer_index_at(dig_y - dig.bite_depth * 0.5)]
	_progress[index] += RobotBore.rate(dig, layer.value_multiplier) * delta
	if _progress[index] < RobotBore.bite_litres(dig):
		return
	_progress[index] = 0.0
	var braced: bool = bear["beam"] or _stand_beam(bear)  # before the bite opens the roof up
	var result: IceCarveResult = GameSession.ice.host_machine_carve(RobotBore.bite_op(dig, bear["spot"] as Vector2, dig_y))
	var list: Array[Dictionary] = bears.duplicate(true)
	var now: Dictionary = list[index]
	if hauled:
		now["pile"] = pile + result.total_litres()
		now["pile_value"] = (now["pile_value"] as float) + result.value_litres
	else:
		_deliver(pile + result.total_litres(), (now["pile_value"] as float) + result.value_litres)
		now["pile"] = 0.0
		now["pile_value"] = 0.0
	now["dig_y"] = dig_y - dig.bite_depth
	now["done"] = dig_y - dig.bite_depth * 2.0 < RobotBore.bottom_y(_pit, dig)
	now["beam"] = braced
	_set_bears(list)


## HOST ONLY. The only place a digger's pile shrinks (a hauler picked it up).
func _apply_take_pile(index: int, amount: float) -> Vector2:
	var pile: float = bears[index]["pile"]
	if pile <= 0.01:
		return Vector2.ZERO
	var value: float = bears[index]["pile_value"]
	var take: float = minf(pile, amount)
	var taken_value: float = value * take / pile
	var list: Array[Dictionary] = bears.duplicate(true)
	list[index]["pile"] = pile - take
	list[index]["pile_value"] = value - taken_value
	_set_bears(list)
	return Vector2(take, taken_value)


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
			var list: Array[Dictionary] = bears.duplicate(true)
			_start_bore(list[i], i)
			_set_bears(list)
			return


# Host: where the bore of `bear` opens under a deep, unbraced ice roof (a
# tunnel or cave, CaveInService.at_risk), it stands a support beam beside
# the hole. True if it stood one.
func _stand_beam(bear: Dictionary) -> bool:
	var cave_ins: CaveInService = GameSession.cave_ins
	if cave_ins == null:
		return false
	var spot: Vector2 = bear["spot"]
	var top: float = bear["top"]
	var mouth: Vector3 = _terrain.to_global(Vector3(spot.x, top, spot.y))
	if not cave_ins.at_risk(mouth):
		return false
	var toward: Vector3 = shop_world() - mouth
	var side: Vector3 = Vector3(toward.z, 0.0, -toward.x).normalized() if Vector2(toward.x, toward.z).length() > 0.01 else Vector3.RIGHT
	return cave_ins.host_place_bear_beam(mouth + side * (config.dig.bore_radius + 0.4))


# A digger with no hauler carries its ice to the hopper itself, or sells it
# at the store when there is none (or it is full).
func _deliver(amount: float, value: float) -> void:
	if amount <= 0.01:
		return
	if _hopper.placed and _hopper.host_room() >= amount:
		_hopper.host_add(amount, value)
	else:
		GameSession.economy.host_sell_ice(value, &"bear_haul", amount)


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
