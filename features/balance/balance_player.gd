class_name BalancePlayer
extends RefCounted
## Plays one simulated game of Frostbound from an empty wallet to claiming
## the final find: digs, carries, sells, buys, digs deeper. Uses the game's
## own numbers (BalanceWorld) and the guesses about people in BalanceConfig.
## Same style and seed = same playthrough. Must NOT touch the real game.

var run: BalanceRun = BalanceRun.new()
var crew: BalanceCrew = BalanceCrew.new()
var shop: BalanceShop = BalanceShop.new()

var _world: BalanceWorld = null
var _guess: BalanceConfig = null
var _slowness: float = 1.0
var _pack: Vector2 = Vector2.ZERO  # litres, value litres
var _pack_layer: int = 0
var _warmth: float = 0.0
var _last_shop: float = 0.0
var _tools_known: int = -1
var _bulk_tool: ToolDefinition = null
var _careful_tool: ToolDefinition = null


## Plays the pit of `seed` in `style` and returns the log. A player with
## `slowness` 2 takes twice as long over everything.
func play(world: BalanceWorld, style: BalanceStyle, seed: int, slowness: float = 1.0) -> BalanceRun:
	_world = world
	_slowness = slowness
	_guess = world.assumed
	run.setup(world, style, seed)
	crew.setup(run)
	shop.setup(run, crew)
	_warmth = world.cold.max_warmth
	while not run.finished and run.time < _guess.max_hours * 3600.0:
		_next_task()
	return run


## Litres a second `tool` clears in `layer` with the team's upgrades. careful = beside a find.
func litres_per_second(tool: ToolDefinition, layer: int, careful: bool = false) -> float:
	var speed: float = 1.0 / run.stat(StatIds.SWING_COOLDOWN, 1.0)
	var share: float = _guess.careful_swing_share * _guess.careful_chip_share if careful else _guess.swing_share
	share *= _world.hardness_share(tool, layer) / _slowness
	if tool.cuts_lines():
		return _world.chip_litres[tool.id] * share
	return _world.chip_litres[tool.id] / tool.swing_cooldown * speed * share


## The owned tool that digs fastest (the hardest layers any owned tool cuts).
func bulk_tool() -> ToolDefinition:
	_pick_tools()
	return _bulk_tool


## The deepest layer the owned tools cut.
func deepest_layer() -> int:
	_pick_tools()
	var tier: int = 0
	for tool: ToolDefinition in _owned_tools():
		if not tool.melts:
			tier = maxi(tier, tool.tier)
	var deepest: int = 0
	for i: int in _world.pit.layers.size():
		if _world.pit.layers[i].min_tool_tier <= tier:
			deepest = i
	return deepest


func _next_task() -> void:
	var target: int = _pick_find() if run.style.digs_finds else -1
	if target >= 0:
		_dig_find(target)
		return
	var deepest: int = deepest_layer()
	var bottom: float = _world.pit.depth()
	var goal: float = _world.layer_top_depth(deepest) + _world.pit.layers[deepest].thickness * 0.5
	var done_with_finds: bool = not run.style.digs_finds or run.all_finds_time >= 0.0
	if deepest == _world.pit.layers.size() - 1 and done_with_finds:
		goal = bottom
	if run.shaft_depth >= bottom - 0.01:
		_claim()
	elif run.shaft_depth < goal - 0.01:
		var layer: int = _world.layer_at(run.shaft_depth + 0.01)
		var to: float = minf(goal, _world.layer_top_depth(layer) + _world.pit.layers[layer].thickness)
		var metres: float = minf(to - run.shaft_depth, 0.5)
		var at: Vector3 = run.open_spots[0]
		_dig(metres * _guess.shaft_area * 1000.0, layer, Vector3(at.x, run.shaft_depth, at.z), false)
		run.shaft_depth += metres
		run.open_spots.append(Vector3(at.x, run.shaft_depth, at.z))
	else:  # waiting for the money for the next tool: widen the hole here
		var at: Vector3 = run.open_spots[0]
		_dig(litres_per_second(bulk_tool(), deepest) * 60.0, deepest, Vector3(at.x, run.shaft_depth, at.z), false)


# The reachable find that takes the least time, or -1. alone = also ones a
# bear is still digging down to.
func _pick_find(alone: bool = false) -> int:
	var deepest: int = deepest_layer()
	var best: int = -1
	var least: float = INF
	for i: int in run.finds.size():
		var find: Dictionary = run.finds[i]
		if find["freed"] or (not find["opened"] and (find["layer"] as int > deepest or (find["claimed"] and not alone))):
			continue
		var work: float = _way_in(find).x + (find["cube"] if find["opened"] else find["clear"] as float)
		var layer: int = find["layer"]
		var seconds: float = work / litres_per_second(bulk_tool(), layer) + (find["hug"] as float) / litres_per_second(_careful_tool, layer, true)
		if seconds < least:
			least = seconds
			best = i
	return _pick_find(true) if best < 0 and not alone else best


# Litres to dig from the nearest open place to the find's top, and the depth
# (m) that digging starts at, as (litres, depth). 0 if a bear dug down to it.
func _way_in(find: Dictionary) -> Vector2:
	if find["opened"]:
		return Vector2.ZERO
	var at: Vector3 = find["at"]
	var top: float = find["top"]
	var best: Vector2 = Vector2(top * _guess.shaft_area, 0.0)
	for spot: Vector3 in run.open_spots:
		var across: float = Vector2(at.x - spot.x, at.z - spot.z).length()
		var metres: float = across * _guess.tunnel_area + absf(top - spot.y) * _guess.shaft_area
		if metres < best.x:
			best = Vector2(metres, minf(spot.y, top))
	var level: int = 0
	for id: StringName in _world.scanner.upgrades:
		level += 1 if run.owns(id) else 0
	return Vector2(best.x * 1000.0 * (1.0 + _guess.search_extra[level]), best.y)


func _dig_find(index: int) -> void:
	var find: Dictionary = run.finds[index]
	var at: Vector3 = find["at"]
	var top: float = find["top"]
	var way: Vector2 = _way_in(find)
	var steps: int = ceili(way.x / 3000.0)
	for i: int in steps:  # through the layers on the way down
		var depth: float = lerpf(way.y, top, (i + 0.5) / steps)
		_dig(way.x / steps, _world.layer_at(depth), Vector3(at.x, depth, at.z), false)
	var layer: int = find["layer"]
	_dig((find["cube"] if find["opened"] else find["clear"]) as float, layer, at, false)
	_dig(find["hug"] as float, layer, at, true)
	_elapse(_guess.find_seconds * _slowness, false)
	run.free_find(index)


# Digs `litres` out of `layer` at `at`, going up whenever the pack is full,
# the cold bites or there is something to buy.
func _dig(litres: float, layer: int, at: Vector3, careful: bool) -> void:
	var left: float = litres
	while left > 0.01 and run.time < _guess.max_hours * 3600.0:
		_pick_tools()
		var tool: ToolDefinition = _careful_tool if careful else _bulk_tool
		var rate: float = litres_per_second(tool, layer, careful)
		var keeps: float = tool.pack_share
		var worth: float = _world.pit.layers[layer].value_multiplier
		if tool.melts:
			keeps = 1.0 if run.stat(StatIds.WATER_CANISTER, 0.0) >= 0.5 else 0.0
			worth *= tool.water_value_ratio
		elif tool.cuts_lines():
			worth *= _world.saws.block_value_multiplier
		var seconds: float = minf(left / rate, _guess.step_seconds)
		if keeps > 0.0:
			seconds = minf(seconds, maxf(_pack_room() / (rate * keeps), 0.01))
		var drain: float = _cold_drain(at.y)
		if drain > 0.0:
			seconds = minf(seconds, maxf(_warmth / drain, 0.01))
		run.dug_at(layer, at.y)
		_elapse(seconds, false)
		_warmth -= drain * seconds
		left -= rate * seconds
		_pack += Vector2(1.0, worth) * rate * seconds * keeps
		_pack_layer = maxi(_pack_layer, layer)
		var wants_shop: bool = run.time - _last_shop > _guess.shop_every and shop.can_buy()
		if _pack_room() <= 0.01 or _warmth <= 0.01 or wants_shop:
			_go_up(at, wants_shop or _warmth <= 0.01)


# Litres of loose ice the pack still takes, squeezed by the compactor.
func _pack_room() -> float:
	return pack_litres() - _pack.x


## Loose litres one trip carries: the pack, pressed compactor_presses times.
func pack_litres() -> float:
	var room: float = run.stat(StatIds.PACK_CAPACITY, _world.pack.base_pack_capacity)
	if not run.owns(_world.machines.compactor_upgrade):
		return room
	var freed: float = 1.0 - 1.0 / run.stat(StatIds.COMPACT_RATIO, _world.machines.compact_ratio)
	var total: float = 0.0
	for i: int in _guess.compactor_presses + 1:
		total += room * pow(freed, i)
	return total


# Sells the pack: by bucket lift if that is quicker, else at the shop.
func _go_up(at: Vector3, to_shop: bool) -> void:
	if run.owns(_world.machines.compactor_upgrade):
		_elapse(_guess.compactor_presses * _guess.compactor_press_seconds, true)
	var climb: float = run.stat(StatIds.CLIMB_SPEED, 1.0)
	var rope: float = _world.rappel.climb_speed if run.owns(_world.rappel.upgrade) else _world.player.ladder_climb_speed
	var up: float = rope * climb
	if run.owns(_world.machines.tether_upgrade):
		up = maxf(up, run.stat(StatIds.TETHER_SPEED, _world.machines.tether_speed))
	var walk: float = 2.0 * crew.metres_to_shop(at) / _world.player.sprint_speed + at.y / up + at.y / (rope * climb) + _guess.shop_seconds
	var bucket: float = run.stat(StatIds.BUCKET_CAPACITY, _world.machines.bucket_capacity)
	var cycle: float = 2.0 * run.stat(StatIds.LIFT_TRIP, _world.machines.trip_base_seconds + _world.machines.trip_seconds_per_metre * at.y)
	# The pack holds pressed ice, so the bucket takes it by its pressed size.
	var pressed: float = _pack.x * run.stat(StatIds.PACK_CAPACITY, _world.pack.base_pack_capacity) / pack_litres()
	var loads: int = maxi(ceili(pressed / bucket), 1)
	var lift: float = 2.0 * _guess.lift_walk / _world.player.sprint_speed + loads * _guess.lift_load_seconds + (loads - 1) * cycle
	if not to_shop and run.owns(_world.machines.lift_upgrade) and at.y > _world.workers.lift_min_depth and lift < walk:
		_elapse(lift, true)
		_sell_pack()
		return
	_elapse(walk, true)
	_warmth = _world.cold.max_warmth
	_sell_pack()
	_empty_hopper()
	shop.visit()
	if run.rich_time < 0.0 and run.money >= shop.cost_of_everything_left():
		run.rich_time = run.time
	_last_shop = run.time


func _sell_pack() -> void:
	run.sell(_pack.x, _pack.y, _pack_layer, BalanceRun.Income.ICE)
	_pack = Vector2.ZERO
	_pack_layer = 0


# Carries the robots' ice from the hopper to the shop, a few trips a visit,
# if that pays better than digging.
func _empty_hopper() -> void:
	var trip: float = 2.0 * _guess.hopper_to_shop / _world.player.sprint_speed + 4.0
	var tool: ToolDefinition = bulk_tool()
	var digging: float = litres_per_second(tool, run.current_layer()) * tool.pack_share * _world.pit.layers[run.current_layer()].value_multiplier
	for i: int in _guess.hopper_trips:
		if crew.stored.x <= 1.0:
			return
		var part: float = minf(pack_litres() / crew.stored.x, 1.0)
		var load: Vector2 = crew.stored * part
		if load.y / (trip * _slowness) < digging:
			return
		crew.stored -= load
		_elapse(trip, true)
		run.sell(load.x, load.y, crew.stored_layer, BalanceRun.Income.CREW)


func _claim() -> void:
	run.claimed_time = run.time
	run.finished = true


func _elapse(seconds: float, travel: bool) -> void:
	var taken: float = seconds * _slowness if travel else seconds  # digging speed is slowed in litres_per_second
	run.pass_time(taken, travel)
	crew.work(taken)


# Warmth lost per second `depth` metres down, with the team's jackets.
func _cold_drain(depth: float) -> float:
	if depth < _world.cold.start_depth:
		return 0.0
	return (_world.cold.drain_at_start + _world.cold.drain_per_metre * (depth - _world.cold.start_depth)) * run.stat(StatIds.COLD_DRAIN, 1.0)


func _owned_tools() -> Array[ToolDefinition]:
	return _world.tools.filter(func(tool: ToolDefinition) -> bool:
		return tool.starts_owned or run.owns(StringName("tool_" + tool.id)))


# The best tool for digging and for the last bit beside a find; looked up
# again only after buying something. Digging: the fastest chipping tool or
# saw that cuts the deepest ice open to the player.
func _pick_tools() -> void:
	if _tools_known == run.owned.size():
		return
	_tools_known = run.owned.size()
	_bulk_tool = null
	_careful_tool = null
	var hardest: int = 0
	for tool: ToolDefinition in _owned_tools():
		hardest = maxi(hardest, 0 if tool.melts else tool.tier)
	var deepest: int = 0
	for i: int in _world.pit.layers.size():
		if _world.pit.layers[i].min_tool_tier <= hardest:
			deepest = i
	var needed: int = _world.pit.layers[deepest].min_tool_tier
	for tool: ToolDefinition in _owned_tools():
		if not tool.melts and tool.tier >= needed and (_bulk_tool == null or _earns(tool, deepest) > _earns(_bulk_tool, deepest)):
			_bulk_tool = tool
		if not tool.cuts_lines() and tool.specimen_impact <= _world.safety.careful_max_impact \
				and (_careful_tool == null or litres_per_second(tool, deepest, true) > litres_per_second(_careful_tool, deepest, true)):
			_careful_tool = tool


# Value a second `tool` puts in the pack in `layer`.
func _earns(tool: ToolDefinition, layer: int) -> float:
	return litres_per_second(tool, layer) * tool.pack_share * (_world.saws.block_value_multiplier if tool.cuts_lines() else 1.0)
