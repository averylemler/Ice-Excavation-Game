class_name ColdCaseService
extends Node
## Cold cases (Avery's roadmap): groups of about 5 finds that tell a story.
## When the last find of a case is freed for the first time, the case is
## closed and the team is paid its reward. Whether a case is closed is worked
## out from CollectionService.records on every PC, so it needs no save
## section of its own; only the reward is host state (EconomyService).
## Must NOT change the collection.

## Every PC: a case was just closed (loaded = true when it was already
## closed in a save or the host's data: no celebration, no reward).
signal case_closed(definition: ColdCaseDefinition, loaded: bool)

const CASES_DIR: String = "res://data/cold_cases"

var _cases: Array[ColdCaseDefinition] = []
var _collection: CollectionService = null


func _ready() -> void:
	for res: Resource in ResourceCatalog.load_all(CASES_DIR):
		var def: ColdCaseDefinition = res as ColdCaseDefinition
		if def != null:
			_cases.append(def)
	_cases.sort_custom(func(a: ColdCaseDefinition, b: ColdCaseDefinition) -> bool: return a.reward < b.reward)


## Listens to the collection. Called by the level.
func setup(collection: CollectionService) -> void:
	_collection = collection
	_collection.collected.connect(_on_collected)


## Every case, cheapest reward first.
func all_cases() -> Array[ColdCaseDefinition]:
	return _cases


## How many of the case's finds the team has freed.
func found_in(case: ColdCaseDefinition) -> int:
	var count: int = 0
	for id: StringName in case.find_ids:
		if _collection != null and _collection.has_found(id):
			count += 1
	return count


## True if every find of the case was freed.
func is_closed(case: ColdCaseDefinition) -> bool:
	return found_in(case) == case.find_ids.size()


## How many cases are closed.
func closed_count() -> int:
	return _cases.filter(is_closed).size()


## Lines for the debug overlay's cases panel.
func debug_lines() -> PackedStringArray:
	var lines: PackedStringArray = PackedStringArray(["closed %d of %d cases" % [closed_count(), _cases.size()]])
	for case: ColdCaseDefinition in _cases:
		lines.append("  %s %d/%d $%d" % [case.id, found_in(case), case.find_ids.size(), case.reward])
	return lines


# Every PC. A case closes exactly when its last missing find is found for the
# first time, so each case is announced (and paid) once.
func _on_collected(definition: SpecimenDefinition, first_time: bool, loaded: bool) -> void:
	if not first_time:
		return
	for case: ColdCaseDefinition in _cases:
		if case.find_ids.has(definition.id) and is_closed(case):
			case_closed.emit(case, loaded)
			if not loaded and Net.is_host():
				_apply_reward(case)


## HOST ONLY. Pays a closed case's reward (EconomyService broadcasts it).
func _apply_reward(case: ColdCaseDefinition) -> void:
	GameSession.economy.host_add_money(case.reward, &"cold_case")
