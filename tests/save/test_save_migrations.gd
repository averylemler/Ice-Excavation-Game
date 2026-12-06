extends TestCase
## Save format upgrades (features/save/save_migrations.gd).


func test_current_version_unchanged() -> void:
	var data: Dictionary = {"schema_version": SaveMigrations.CURRENT_SCHEMA, "sections": {"economy": {"money": 5}}}
	check_eq(SaveMigrations.migrate(data.duplicate(true)), data, "current saves pass through")


func test_v0_gets_header_and_sections() -> void:
	var v0: Dictionary = {"economy": {"money": 12}, "upgrades": {"owned": PackedStringArray(["sharpened_pick"])}}
	var out: Dictionary = SaveMigrations.migrate(v0)
	check_eq(out.get("schema_version"), 1, "now version 1")
	var sections: Dictionary = out.get("sections", {})
	var economy: Dictionary = sections.get("economy", {})
	check_eq(economy.get("money"), 12, "money kept")


func test_newer_save_rejected() -> void:
	check(SaveMigrations.migrate({"schema_version": 999}).is_empty(), "save from a newer game is refused, not misread")
