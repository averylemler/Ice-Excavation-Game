class_name CasesTab
extends ScrollContainer
## The Pit menu's "Cases" tab: every cold case with its story, which of its
## finds are in the museum (names of missing finds stay "???"), and the reward.
## READ-ONLY: reads ColdCaseService and CollectionService.

const CLOSED: Color = Color(0.45, 0.9, 0.5)

var _box: VBoxContainer = VBoxContainer.new()
var _cases: ColdCaseService = null
var _collection: CollectionService = null


func _ready() -> void:
	name = "Cases"
	horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_box.add_theme_constant_override("separation", 6)
	add_child(_box)


## Connects to the services it shows.
func bind(cases: ColdCaseService, collection: CollectionService) -> void:
	_cases = cases
	_collection = collection


## Rebuilds the list. Called when the menu opens or a find is freed.
func refresh() -> void:
	for child: Node in _box.get_children():
		_box.remove_child(child)
		child.queue_free()
	if _cases == null:
		return
	_label("Cold cases: %d of %d closed" % [_cases.closed_count(), _cases.all_cases().size()], 22)
	_label("Free every find in a case to close it and collect the reward.", 14).modulate = Color(1, 1, 1, 0.7)
	for case: ColdCaseDefinition in _cases.all_cases():
		_box.add_child(HSeparator.new())
		var closed: bool = _cases.is_closed(case)
		var head: Label = _label("%s   %d / %d   %s" % [case.title, _cases.found_in(case), case.find_ids.size(),
				"CLOSED" if closed else "reward %s" % Format.money(case.reward)], 19)
		if closed:
			head.modulate = CLOSED
		_label(case.story, 14).modulate = Color(1, 1, 1, 0.75)
		var names: PackedStringArray = PackedStringArray()
		for id: StringName in case.find_ids:
			names.append(("[x] " + _name_of(id)) if _collection.has_found(id) else "[ ] ???")
		_label("   ".join(names), 15)


## Number of cases listed (tests).
func shown_cases() -> int:
	return _cases.all_cases().size() if _cases != null else 0


func _name_of(id: StringName) -> String:
	for def: SpecimenDefinition in _collection.all_definitions():
		if def.id == id:
			return def.display_name
	return String(id)


func _label(text: String, size: int) -> Label:
	var l: Label = Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", size)
	_box.add_child(l)
	return l
