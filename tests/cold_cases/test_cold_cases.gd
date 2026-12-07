extends TestCase
## Cold cases: every case names real finds, closing one pays its reward once,
## and a loaded save doesn't pay again. See DECISIONS "Cold cases".

var level: Node3D = null
var cases: ColdCaseService = null
var collection: CollectionService = null


func before_each() -> void:
	SaveService.save_dir = "user://test_saves"
	SaveService.delete_save()
	level = (load("res://levels/pit_site.tscn") as PackedScene).instantiate() as Node3D
	tree.root.add_child(level)
	await wait_frames(3)
	cases = level.find_children("*", "ColdCaseService", true, false)[0] as ColdCaseService
	collection = GameSession.collection
	collection.host_clear()


func after_each() -> void:
	SaveService.delete_save()
	level.queue_free()
	await wait_frames(2)


func _case(id: StringName) -> ColdCaseDefinition:
	for case: ColdCaseDefinition in cases.all_cases():
		if case.id == id:
			return case
	return null


func test_every_case_names_real_finds() -> void:
	check(cases.all_cases().size() >= 6, "at least 6 cases")
	var seen: Dictionary[StringName, bool] = {}
	for case: ColdCaseDefinition in cases.all_cases():
		check(not seen.has(case.id), "%s id is unique" % case.id)
		seen[case.id] = true
		check(case.find_ids.size() >= 4 and case.find_ids.size() <= 6, "%s has about 5 finds" % case.id)
		check(case.reward > 0 and case.title != "" and case.story != "", "%s has a title, story and reward" % case.id)
		for id: StringName in case.find_ids:
			check(collection.all_definitions().any(func(d: SpecimenDefinition) -> bool: return d.id == id),
				"%s: find '%s' exists" % [case.id, id])


func test_closing_a_case_pays_once() -> void:
	var case: ColdCaseDefinition = _case(&"lost_expedition")
	check(case != null, "the Lost Expedition case exists")
	if case == null:
		return
	var closed: Array[StringName] = []
	cases.case_closed.connect(func(def: ColdCaseDefinition, loaded: bool) -> void:
		if not loaded:
			closed.append(def.id))
	var money: int = GameSession.economy.get_money()
	for i: int in case.find_ids.size() - 1:
		collection.host_collect(case.find_ids[i])
	check(not cases.is_closed(case), "one find still missing")
	check_eq(GameSession.economy.get_money(), money, "no reward yet")
	collection.host_collect(case.find_ids[case.find_ids.size() - 1])
	check(cases.is_closed(case), "closed")
	check_eq(closed, [&"lost_expedition"] as Array[StringName], "announced once")
	check_eq(GameSession.economy.get_money(), money + case.reward, "reward paid")
	collection.host_collect(case.find_ids[0])
	check_eq(GameSession.economy.get_money(), money + case.reward, "freeing a find again pays nothing more")
	collection.load_snapshot(collection.get_snapshot())
	check_eq(GameSession.economy.get_money(), money + case.reward, "loading a save pays nothing more")
	check(cases.is_closed(case), "still closed after loading")
	check_eq(cases.closed_count(), 1, "one case closed")


func test_cases_tab_lists_every_case() -> void:
	var tabs: Array[Node] = level.find_children("*", "CasesTab", true, false)
	check_eq(tabs.size(), 1, "the Pit menu has a Cases tab")
	if tabs.is_empty():
		return
	var tab: CasesTab = tabs[0] as CasesTab
	tab.refresh()
	check_eq(tab.shown_cases(), cases.all_cases().size(), "every case listed")
