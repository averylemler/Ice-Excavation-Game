extends TestCase
## Save format upgrades (features/save/save_migrations.gd).


func test_current_version_unchanged() -> void:
	var data: Dictionary = {"schema_version": SaveMigrations.CURRENT_SCHEMA, "sections": {"economy": {"money": 5}}}
	check_eq(SaveMigrations.migrate(data.duplicate(true)), data, "current saves pass through")


func test_v0_gets_header_and_sections() -> void:
	var v0: Dictionary = {"economy": {"money": 12}, "upgrades": {"owned": PackedStringArray(["sharpened_pick"])}}
	var out: Dictionary = SaveMigrations.migrate(v0)
	check_eq(out.get("schema_version"), SaveMigrations.CURRENT_SCHEMA, "now current version")
	var sections: Dictionary = out.get("sections", {})
	var economy: Dictionary = sections.get("economy", {})
	check_eq(economy.get("money"), 12, "money kept")


func test_newer_save_rejected() -> void:
	check(SaveMigrations.migrate({"schema_version": 999}).is_empty(), "save from a newer game is refused, not misread")


func test_v1_freed_fox_unlocks_next_level() -> void:
	# A save from the first prototype, after freeing the fox (Avery's case, B-003).
	var v1: Dictionary = {"schema_version": 1, "sections": {"specimen": {"condition": 0.0, "freed": true}}}
	var out: Dictionary = SaveMigrations.migrate(v1)
	var sections: Dictionary = out["sections"]
	var prog: Dictionary = sections.get("progression", {})
	var records: Dictionary = prog.get("records", {})
	check(records.has("arctic_fox"), "freed fox is recorded in the compendium")
	check_eq(prog.get("current_id"), "arctic_fox", "still on the fox level")


func test_v1_unfreed_fox_stays_locked() -> void:
	var v1: Dictionary = {"schema_version": 1, "sections": {"specimen": {"condition": 80.0, "freed": false}}}
	var sections: Dictionary = SaveMigrations.migrate(v1)["sections"]
	var records: Dictionary = (sections["progression"] as Dictionary)["records"]
	check(records.is_empty(), "nothing found yet")


func test_v2_keeps_the_ice_pick_and_maps_old_tool_upgrades() -> void:
	# Before the tool ladder everyone had the Ice Pick for free (DECISIONS "Tool ladder").
	var v2: Dictionary = {"schema_version": 2, "sections": {"upgrades": {"owned": PackedStringArray(
			["sharpened_pick", "steel_pickaxe", "bigger_pack_1"])}}}
	var sections: Dictionary = SaveMigrations.migrate(v2)["sections"]
	var owned: PackedStringArray = (sections["upgrades"] as Dictionary)["owned"]
	for id: String in ["tool_spoon", "tool_chisel", "tool_ice_pick", "tool_steel_pickaxe", "bigger_pack_1"]:
		check(owned.has(id), "owns %s" % id)
	check(not owned.has("sharpened_pick"), "old size upgrade removed")
	check(not owned.has("steel_pickaxe"), "old id replaced by the tool")


func test_v2_level_position_becomes_find_id() -> void:
	# Old saves stored "level 2" = penguins; bone and fish now come first.
	var v2: Dictionary = {"schema_version": 2, "sections": {"progression": {"current": 1, "records": {"arctic_fox": {}}}}}
	var sections: Dictionary = SaveMigrations.migrate(v2)["sections"]
	var prog: Dictionary = sections["progression"]
	check_eq(prog.get("current_id"), "penguin_pair", "still on the penguins")
	check(not prog.has("current"), "old position removed")


func test_v3_pit_is_replaced_but_progress_kept() -> void:
	# The deep pit (schema 4): the old shallow pit's ice can't fit, everything else stays.
	var v3: Dictionary = {"schema_version": 3, "sections": {
		"pit": {"seed": 1234, "size": 1}, "ice": {"volume": PackedByteArray([1, 2])},
		"specimen": {"finds": []}, "machines": {"ladders": []}, "rappel": {"ropes": []},
		"economy": {"money": 900}, "upgrades": {"owned": PackedStringArray(["scanner_1"])},
		"collection": {"records": {"old_boot": {}}}}}
	var sections: Dictionary = SaveMigrations.migrate(v3)["sections"]
	for key: String in ["ice", "specimen", "machines", "rappel"]:
		check(not sections.has(key), "%s dropped" % key)
	var pit: Dictionary = sections["pit"]
	var new_seed: int = pit.get("seed", 0)
	check(new_seed != 1234 and new_seed > 0, "a new pit seed")
	check_eq(pit.get("size"), 1, "same pit size")
	check_eq((sections["economy"] as Dictionary).get("money"), 900, "money kept")
	check(sections.has("collection") and sections.has("upgrades"), "collection and upgrades kept")
