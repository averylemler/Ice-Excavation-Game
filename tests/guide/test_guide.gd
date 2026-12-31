extends TestCase
## The guide's data (Avery: teach the first 30 minutes): every goal and hint
## points at real upgrades, keys, places and events, and the bear's way over
## the ice goes around what is in it.


func test_goals_are_complete() -> void:
	var catalog: Dictionary[StringName, bool] = _upgrade_ids()
	var kinds: Dictionary[int, bool] = {}
	for res: Resource in ResourceCatalog.load_all(Guide.GOAL_DIR):
		var goal: GuideGoal = res as GuideGoal
		check(goal != null, "%s is a goal" % res.resource_path)
		check(goal.title != "" and goal.text != "", "%s has words" % res.resource_path)
		check(goal.kind != GuideGoal.Kind.UPGRADE or catalog.has(goal.target), "%s: upgrade %s exists" % [goal.title, goal.target])
		for action: StringName in [goal.action, goal.ready_action]:
			check(action == &"" or InputMap.has_action(action), "%s: key %s exists" % [goal.title, action])
		for spot: StringName in [goal.spot, goal.ready_spot]:
			check(spot == &"" or PitSiteGuide.MARKER_HEIGHTS.has(spot), "%s: place %s exists" % [goal.title, spot])
		check(not goal.bear_leads or goal.bear_says != "", "%s: the bear says something" % goal.title)
		kinds[goal.kind] = true
	check_eq(kinds.size(), GuideGoal.Kind.size(), "every kind of goal is used")


func test_hints_are_complete() -> void:
	var events: Array[StringName] = [&"pack_full", &"find_seen", &"find_hurt", &"find_freed", &"hole", &"dark", &"cold",
			&"dusk", &"letter", &"deeper", &"fell_in", &"building", &"bear_hired"]
	var used: Dictionary[StringName, bool] = {}
	var ids: Dictionary[StringName, bool] = {}
	var catalog: Dictionary[StringName, bool] = _upgrade_ids()
	for res: Resource in ResourceCatalog.load_all(GuideHints.HINT_DIR):
		var hint: GuideHint = res as GuideHint
		check(hint.id != &"" and not ids.has(hint.id), "%s has its own id" % res.resource_path)
		ids[hint.id] = true
		check(hint.title != "" and hint.text != "", "%s has words" % hint.id)
		check(hint.action == &"" or InputMap.has_action(hint.action), "%s: key %s exists" % [hint.id, hint.action])
		check(not hint.triggers.is_empty(), "%s has a trigger" % hint.id)
		for trigger: StringName in hint.triggers:
			used[trigger] = true
			var name: String = String(trigger)
			check(events.has(trigger) or (name.begins_with("buy:") and catalog.has(StringName(name.trim_prefix("buy:")))),
					"%s: trigger %s exists" % [hint.id, trigger])
	for event: StringName in events:
		check(used.has(event), "event %s has a hint" % event)


func _upgrade_ids() -> Dictionary[StringName, bool]:
	var ids: Dictionary[StringName, bool] = {}
	for dir: String in ["res://data/upgrades/", "res://data/upgrades/automation/", "res://data/upgrades/building/", "res://data/upgrades/pit/"]:
		for res: Resource in ResourceCatalog.load_all(dir):
			if res is UpgradeDefinition:
				ids[(res as UpgradeDefinition).id] = true
	return ids
