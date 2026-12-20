class_name VillageService
extends Node
## The polar bear's town, Bearville. Every litre of ice sold to the bear (at
## its stand, or through the bucket lift) counts toward the next building in
## VillageConfig.plan (homes and a few special buildings: fire pit, town
## square, ice tower, lodge, great hall);
## the view has the bear build the next building in stages as it is paid
## for (partly built buildings, Avery) and finishes it once enough is sold, out of the deepest
## ice it bought for it (deeper layers have their own colour, Avery).
## EconomyService.ice_sold (host) -> _apply_sale() -> _apply_build() ->
## _on_building_applied() on every PC -> building_added (VillageView plays
## the bear's trip). Saved as section "village", kept across pits.
## Must NOT change money, packs or ice.

## Emitted on every PC when the litres toward the next building change (the
## bear raises that building a bit more). loaded = from a save, a join or a
## clear (shown at once, no bear trip).
signal progress_changed(toward: float, needed: float, loaded: bool)
## Emitted on every PC for each new building. loaded = from a save or a join
## (shown at once, no bear trip).
signal building_added(index: int, grade: int, loaded: bool)
## Emitted on every PC when the deepest ice the bear ever bought changes.
signal best_grade_changed(grade: int)
## Emitted on every PC before the whole village is replaced (load, clear).
signal reset()

@export var config: VillageConfig

## Layer index of the ice each building is made of, in build order.
var buildings: PackedInt32Array = PackedInt32Array()
## Deepest layer of ice the bear ever bought (-1 = none yet).
var best_grade: int = -1
## Litres of ice sold toward the next building.
var toward: float = 0.0
## Deepest layer of ice sold toward the next building (its colour while the
## bear is still building it). -1 = none yet.
var next_grade: int = -1

var _layer_values: PackedFloat32Array = PackedFloat32Array()
var _layer_names: PackedStringArray = PackedStringArray()


func _ready() -> void:
	assert(config != null, "VillageService needs a VillageConfig")


## Listens for ice sales and learns the layer prices. Called by the level.
func setup(economy: EconomyService, pit_config: PitConfig) -> void:
	_layer_values.clear()
	_layer_names.clear()
	for layer: PitLayer in pit_config.layers:
		_layer_values.append(layer.value_multiplier)
		_layer_names.append(layer.display_name)
	economy.ice_sold.connect(func(_dollars: int, litres: float, best_rate: float) -> void:
		if Net.is_host():
			_apply_sale(litres, grade_for_rate(best_rate)))


## Litres needed for the building after the ones already built.
func needed() -> float:
	var scale: float = GameSession.upgrades.get_stat(StatIds.BUILD_COST, 1.0) if GameSession.upgrades != null else 1.0
	return config.first_building_litres * pow(config.building_growth, buildings.size()) * scale


## Number of buildings in the finished town.
func max_buildings() -> int:
	return config.plan.size()


## True once every plot is built.
func is_complete() -> bool:
	return buildings.size() >= max_buildings()


## How many buildings the bear can finish with the deepest ice it has bought
## (VillageConfig.buildings_per_layer).
func cap() -> int:
	var caps: PackedInt32Array = config.buildings_per_layer
	if caps.is_empty():
		return max_buildings()
	return mini(caps[clampi(best_grade, 0, caps.size() - 1)], max_buildings())


## True while the next building waits for deeper ice (the cap is reached).
func waits_for_deeper_ice() -> bool:
	return not is_complete() and buildings.size() >= cap()


## Layer whose ice lets the bear finish the next building (-1 = none needed).
func grade_needed() -> int:
	if not waits_for_deeper_ice():
		return -1
	var caps: PackedInt32Array = config.buildings_per_layer
	for i: int in caps.size():
		if caps[i] > buildings.size():
			return i
	return -1


## How much of the next building is paid for (0..1). While it waits for
## deeper ice it stops at VillageConfig.waiting_fraction.
func next_fraction() -> float:
	if is_complete():
		return 0.0
	var fraction: float = clampf(toward / needed(), 0.0, 1.0)
	if waits_for_deeper_ice():
		fraction = minf(fraction, config.waiting_fraction)
	return fraction


## Litres of ice the bear stores up before it rides over to build
## (VillageConfig.trip_lbs).
func trip_litres() -> float:
	return maxf(IceWeight.litres_from_lbs(config.trip_lbs), 0.001)


## How much of the next building the bear should have built (0..1): only
## whole trips' worth of ice (trip_litres), so it rides over every 500 lbs.
func built_fraction() -> float:
	if is_complete():
		return 0.0
	var trips: float = floorf(toward / trip_litres() + 0.0001)
	return minf(trips * trip_litres() / needed(), next_fraction())


## How many finished buildings are one of `kinds` (e.g. igloos; WorkerService).
func count_built(kinds: Array[StringName]) -> int:
	var count: int = 0
	for index: int in buildings.size():
		if kinds.has(kind_of(index)):
			count += 1
	return count


## Building id ("igloo", "lodge", ...) of building number `index`.
func kind_of(index: int) -> StringName:
	var plan: Array[StringName] = config.plan
	return plan[index] if index >= 0 and index < plan.size() else &"igloo"


## The pit layer whose ice is worth `rate` dollars-value per litre (the
## deepest layer whose value multiplier is at most that). -1 if unknown.
func grade_for_rate(rate: float) -> int:
	if rate <= 0.0:
		return -1
	var grade: int = 0
	for i: int in _layer_values.size():
		if _layer_values[i] <= rate * 1.001:
			grade = i
	return grade


## Display name of a layer's ice ("Blue Ice"), or "" if unknown.
func grade_name(grade: int) -> String:
	return _layer_names[grade] if grade >= 0 and grade < _layer_names.size() else ""


## Number of layers the bear knows prices for.
func layer_count() -> int:
	return _layer_values.size()


## Value multiplier of a layer's ice (1 = top layer).
func layer_value(grade: int) -> float:
	return _layer_values[grade] if grade >= 0 and grade < _layer_values.size() else 1.0


## Colour of a layer's ice blocks.
func grade_color(grade: int) -> Color:
	var colors: Array[Color] = config.layer_colors
	if colors.is_empty():
		return Color.WHITE
	return colors[clampi(grade, 0, colors.size() - 1)]


## HOST ONLY (cheats, tests): counts a sale of `litres` of `grade` ice.
func host_add_sale(litres: float, grade: int) -> void:
	assert(Net.is_host())
	_apply_sale(litres, grade)


## HOST ONLY (cheats): forgets the whole village.
func host_clear() -> void:
	assert(Net.is_host())
	load_snapshot({})
	_rpc_load.rpc(get_snapshot())


## Save / late-join data.
func get_snapshot() -> Dictionary:
	return {"buildings": Array(buildings), "best": best_grade, "toward": toward, "grade_toward": next_grade}


## Restores get_snapshot() data.
func load_snapshot(data: Dictionary) -> void:
	reset.emit()
	buildings = PackedInt32Array()
	var saved: Array = data.get("buildings", [])
	var grade_toward: float = data.get("grade_toward", -1)
	var saved_toward: float = data.get("toward", 0.0)
	var best: float = data.get("best", -1)
	toward = saved_toward
	next_grade = roundi(grade_toward)
	if roundi(best) != best_grade:
		best_grade = roundi(best)
		best_grade_changed.emit(best_grade)
	for entry: Variant in saved:
		var grade: int = roundi(float(str(entry)))
		buildings.append(grade)
		building_added.emit(buildings.size() - 1, grade, true)
	progress_changed.emit(toward, needed(), true)


## Lines for the debug overlay's village panel.
func debug_lines() -> PackedStringArray:
	var lines: PackedStringArray = PackedStringArray([
		"buildings %d / %d  next %.0f / %.0f L" % [buildings.size(), max_buildings(), toward, needed()],
		"best ice: %s (layer %d), next building: layer %d" % [grade_name(best_grade), best_grade, next_grade],
		"cap %d buildings with this ice%s" % [cap(), ", waiting for %s" % grade_name(grade_needed()) if waits_for_deeper_ice() else ""]])
	for i: int in range(maxi(0, buildings.size() - 4), buildings.size()):
		lines.append("  #%d %s of %s" % [i, kind_of(i), grade_name(buildings[i])])
	return lines


## HOST ONLY. The only place sales are counted toward buildings.
func _apply_sale(litres: float, grade: int) -> void:
	if litres <= 0.0 or is_complete():
		return
	# Never more than one building banked (BUGS B-029): older saves may hold more.
	var total: float = minf(toward, needed()) + litres
	var grade_now: int = maxi(next_grade, grade)
	if grade > best_grade:
		_set_progress(toward, grade, next_grade)  # deeper ice raises the cap before building
	while not is_complete() and total >= needed() and buildings.size() < cap():
		total -= needed()
		_set_progress(0.0, maxi(best_grade, grade), -1)  # keep peers' order: finished, then the next one
		_apply_build(grade_now if grade_now >= 0 else maxi(best_grade, 0))
		grade_now = grade  # what's left over of this sale starts the next one
	if waits_for_deeper_ice():
		# Waiting for deeper ice: keep only what finishes the waiting building,
		# so a pile of banked ice can't build the next layer's share all at once
		# the moment that ice is sold (Avery, BUGS B-029).
		total = minf(total, needed())
	_set_progress(total, maxi(best_grade, grade), grade_now if total > 0.0 else -1)


## HOST ONLY. Adds one building made of `grade` ice.
func _apply_build(grade: int) -> void:
	_on_building_applied(grade)
	_on_building_applied_remote.rpc(grade)


func _set_progress(new_toward: float, best: int, grade: int) -> void:
	_on_progress_applied(new_toward, best, grade)
	_on_progress_applied_remote.rpc(new_toward, best, grade)


## Host -> other peers.
@rpc("authority", "call_remote", "reliable")
func _on_building_applied_remote(grade: int) -> void:
	_on_building_applied(grade)


## Host -> other peers.
@rpc("authority", "call_remote", "reliable")
func _on_progress_applied_remote(new_toward: float, best: int, grade: int) -> void:
	_on_progress_applied(new_toward, best, grade)


## Host -> other peers: replace everything (after a clear).
@rpc("authority", "call_remote", "reliable")
func _rpc_load(data: Dictionary) -> void:
	load_snapshot(data)


## Every PC: store and announce a new building.
func _on_building_applied(grade: int) -> void:
	buildings.append(grade)
	if grade > best_grade:
		best_grade = grade
		best_grade_changed.emit(grade)
	building_added.emit(buildings.size() - 1, grade, false)


## Every PC: store and announce the progress toward the next building.
func _on_progress_applied(new_toward: float, best: int, grade: int) -> void:
	toward = new_toward
	next_grade = grade
	if best != best_grade:
		best_grade = best
		best_grade_changed.emit(best)
	progress_changed.emit(toward, needed(), false)
