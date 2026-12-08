class_name VillageService
extends Node
## The polar bear's igloo village. Every dollar of ice sold to the bear (at
## its stand, or through the bucket lift) counts toward the next building;
## when enough is sold the bear builds it, out of the deepest ice it bought
## since the last one (deeper layers have their own colour, Avery).
## EconomyService.ice_sold (host) -> _apply_sale() -> _apply_build() ->
## _on_building_applied() on every PC -> building_added (VillageView plays
## the bear's trip). Saved as section "village", kept across pits.
## Must NOT change money, packs or ice.

## Emitted on every PC when the dollars toward the next building change.
signal progress_changed(toward: float, needed: float)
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
## Dollars sold toward the next building.
var toward: float = 0.0

var _layer_values: PackedFloat32Array = PackedFloat32Array()
var _layer_names: PackedStringArray = PackedStringArray()
var _grade_toward: int = -1  # host: deepest ice sold since the last building


func _ready() -> void:
	assert(config != null, "VillageService needs a VillageConfig")


## Listens for ice sales and learns the layer prices. Called by the level.
func setup(economy: EconomyService, pit_config: PitConfig) -> void:
	_layer_values.clear()
	_layer_names.clear()
	for layer: PitLayer in pit_config.layers:
		_layer_values.append(layer.value_multiplier)
		_layer_names.append(layer.display_name)
	economy.ice_sold.connect(func(dollars: int, best_rate: float) -> void:
		if Net.is_host():
			_apply_sale(dollars, grade_for_rate(best_rate)))


## Dollars needed for the building after the ones already built.
func needed() -> float:
	return config.first_building_dollars * pow(config.building_growth, buildings.size())


## True once every plot is built.
func is_complete() -> bool:
	return buildings.size() >= config.max_buildings


## Building id ("igloo", "tower", ...) of building number `index`.
func kind_of(index: int) -> StringName:
	var plan: Array[StringName] = config.plan
	if plan.is_empty():
		return &"igloo"
	if index < plan.size():
		return plan[index]
	var from: int = clampi(config.repeat_from, 0, plan.size() - 1)
	return plan[from + (index - plan.size()) % (plan.size() - from)]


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


## HOST ONLY (cheats, tests): counts a sale of `dollars` of `grade` ice.
func host_add_sale(dollars: float, grade: int) -> void:
	assert(Net.is_host())
	_apply_sale(dollars, grade)


## HOST ONLY (cheats): forgets the whole village.
func host_clear() -> void:
	assert(Net.is_host())
	_grade_toward = -1
	load_snapshot({})
	_rpc_load.rpc(get_snapshot())


## Save / late-join data.
func get_snapshot() -> Dictionary:
	return {"buildings": Array(buildings), "best": best_grade, "toward": toward, "grade_toward": _grade_toward}


## Restores get_snapshot() data.
func load_snapshot(data: Dictionary) -> void:
	reset.emit()
	buildings = PackedInt32Array()
	var saved: Array = data.get("buildings", [])
	var grade_toward: float = data.get("grade_toward", -1)
	var saved_toward: float = data.get("toward", 0.0)
	var best: float = data.get("best", -1)
	_grade_toward = roundi(grade_toward)
	_on_progress_applied(saved_toward, roundi(best))
	for entry: Variant in saved:
		var grade: int = roundi(float(str(entry)))
		buildings.append(grade)
		building_added.emit(buildings.size() - 1, grade, true)
	progress_changed.emit(toward, needed())


## Lines for the debug overlay's village panel.
func debug_lines() -> PackedStringArray:
	var lines: PackedStringArray = PackedStringArray([
		"buildings %d / %d  next $%.0f / $%.0f" % [buildings.size(), config.max_buildings, toward, needed()],
		"best ice: %s (layer %d), since last building: layer %d" % [grade_name(best_grade), best_grade, _grade_toward]])
	for i: int in range(maxi(0, buildings.size() - 4), buildings.size()):
		lines.append("  #%d %s of %s" % [i, kind_of(i), grade_name(buildings[i])])
	return lines


## HOST ONLY. The only place sales are counted toward buildings.
func _apply_sale(dollars: float, grade: int) -> void:
	if dollars <= 0.0 or is_complete():
		return
	_grade_toward = maxi(_grade_toward, grade)
	var total: float = toward + dollars
	while not is_complete() and total >= needed():
		total -= needed()
		_apply_build(_grade_toward if _grade_toward >= 0 else maxi(best_grade, 0))
		_grade_toward = -1
	_set_progress(total, maxi(best_grade, grade))


## HOST ONLY. Adds one building made of `grade` ice.
func _apply_build(grade: int) -> void:
	_on_building_applied(grade)
	_on_building_applied_remote.rpc(grade)


func _set_progress(new_toward: float, best: int) -> void:
	_on_progress_applied(new_toward, best)
	_on_progress_applied_remote.rpc(new_toward, best)


## Host -> other peers.
@rpc("authority", "call_remote", "reliable")
func _on_building_applied_remote(grade: int) -> void:
	_on_building_applied(grade)


## Host -> other peers.
@rpc("authority", "call_remote", "reliable")
func _on_progress_applied_remote(new_toward: float, best: int) -> void:
	_on_progress_applied(new_toward, best)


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
	progress_changed.emit(toward, needed())


## Every PC: store and announce the progress toward the next building.
func _on_progress_applied(new_toward: float, best: int) -> void:
	toward = new_toward
	if best != best_grade:
		best_grade = best
		best_grade_changed.emit(best)
	progress_changed.emit(toward, needed())
