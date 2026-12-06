class_name SaveMigrations
## Upgrades old save data to the current format, one version step at a time,
## so old saves never break silently. When the save format changes:
## 1. bump CURRENT_SCHEMA, 2. add `_migrate_<old>_to_<new>`, 3. add it to
## migrate(), 4. add a test in tests/save/test_save_migrations.gd.

const CURRENT_SCHEMA: int = 1


## Returns the data upgraded to CURRENT_SCHEMA, or {} if it cannot be read.
static func migrate(data: Dictionary) -> Dictionary:
	var version: int = data.get("schema_version", 0)
	if version > CURRENT_SCHEMA:
		return {}  # saved by a newer game version
	if version == 0:
		data = _migrate_0_to_1(data)
		version = 1
	return data


## Version 0 = development saves from before the header existed: the service
## sections sat at the top level. Version 1 nests them under "sections".
static func _migrate_0_to_1(data: Dictionary) -> Dictionary:
	var sections: Dictionary = {}
	for key: Variant in data:
		sections[key] = data[key]
	return {"schema_version": 1, "game_version": "pre-1", "saved_at": "", "sections": sections}
