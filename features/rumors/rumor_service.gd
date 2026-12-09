class_name RumorService
extends Node
## Delivers rumor letters in the open pit: one when a pit starts, one the
## first time anyone chips into each deeper layer, and one when every find is
## freed (pointing at the big end goal: an ancient civilization deep in the
## ice). Host decides; every PC keeps the list. Light stub for the trial.
## Must NOT change ice, money or finds.

## Every PC: a new letter arrived (also used for the HUD message).
signal letter_delivered(letter: RumorLetter)

const LETTERS_DIR: String = "res://data/rumors"

## Letters received, in delivery order.
var delivered: Array[RumorLetter] = []
## Deepest layer anyone has chipped (host keeps it; saved).
var deepest_layer: int = -1

var _all: Array[RumorLetter] = []
var _config: PitConfig = null
var _specimens: SpecimenService = null


func _ready() -> void:
	for res: Resource in ResourceCatalog.load_all(LETTERS_DIR):
		var letter: RumorLetter = res as RumorLetter
		if letter != null:
			_all.append(letter)
	_all.sort_custom(func(a: RumorLetter, b: RumorLetter) -> bool: return a.order < b.order)


## Connects to the pit's events. Called once by the level.
func setup(config: PitConfig, ice: IceService, specimens: SpecimenService, pit: PitService) -> void:
	_config = config
	_specimens = specimens
	ice.carve_applied.connect(_on_carve_applied)
	specimens.specimen_freed.connect(func(_d: SpecimenDefinition, _c: float, _b: int) -> void: _on_freed())
	pit.pit_started.connect(func(_seed: int, fresh: bool) -> void: _on_pit_started(fresh))


## Save / late-join data.
func get_snapshot() -> Dictionary:
	var ids: Array[StringName] = []
	for letter: RumorLetter in delivered:
		ids.append(letter.id)
	return {"delivered": ids, "deepest": deepest_layer}


## Restores get_snapshot() data (no "new letter" messages).
func load_snapshot(data: Dictionary) -> void:
	var ids: Array = data.get("delivered", [])
	delivered.clear()
	for id: Variant in ids:
		var letter: RumorLetter = _find(StringName(str(id)))
		if letter != null:
			delivered.append(letter)
	deepest_layer = data.get("deepest", -1)


## Lines for the debug overlay's rumors panel.
func debug_lines() -> PackedStringArray:
	return PackedStringArray(["letters %d / %d, deepest layer reached %d" % [delivered.size(), _all.size(), deepest_layer + 1]])


## HOST ONLY: delivers a letter by id (cheat `letter`). Returns false if unknown.
func host_deliver(id: StringName) -> bool:
	assert(Net.is_host())
	if _find(id) == null:
		return false
	_deliver(_find(id))
	return true


func _on_pit_started(fresh: bool) -> void:
	delivered.clear()
	deepest_layer = -1
	if Net.is_host() and fresh:
		_deliver_matching(RumorLetter.Trigger.PIT_STARTED, 0)


func _on_carve_applied(op: CarveOp, result: IceCarveResult, _by_peer: int) -> void:
	if not Net.is_host() or result.total_litres() <= 0.0:
		return
	var layer: int = _config.layer_index_at(op.entry_point().y)  # a beam's hit end, not its middle
	while layer > deepest_layer:
		deepest_layer += 1
		_deliver_matching(RumorLetter.Trigger.LAYER_REACHED, deepest_layer)


func _on_freed() -> void:
	if Net.is_host() and _specimens.freed_count() == _specimens.finds.size():
		_deliver_matching(RumorLetter.Trigger.ALL_FINDS_FREED, 0)


func _deliver_matching(trigger: RumorLetter.Trigger, layer: int) -> void:
	for letter: RumorLetter in _all:
		if letter.trigger == trigger and (trigger != RumorLetter.Trigger.LAYER_REACHED or letter.layer == layer):
			_deliver(letter)


## HOST ONLY.
func _deliver(letter: RumorLetter) -> void:
	if delivered.has(letter):
		return
	_on_letter_applied(letter.id)
	_on_letter_applied_remote.rpc(letter.id)


@rpc("authority", "call_remote", "reliable")
func _on_letter_applied_remote(id: StringName) -> void:
	_on_letter_applied(id)


## Every PC.
func _on_letter_applied(id: StringName) -> void:
	var letter: RumorLetter = _find(id)
	if letter == null or delivered.has(letter):
		return
	delivered.append(letter)
	letter_delivered.emit(letter)


func _find(id: StringName) -> RumorLetter:
	for letter: RumorLetter in _all:
		if letter.id == id:
			return letter
	return null
