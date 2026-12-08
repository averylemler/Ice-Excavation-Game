class_name SaveMigrations
## Upgrades old save data to the current format, one version step at a time,
## so old saves never break silently. When the save format changes:
## 1. bump CURRENT_SCHEMA, 2. add `_migrate_<old>_to_<new>`, 3. add it to
## migrate(), 4. add a test in tests/save/test_save_migrations.gd.

const CURRENT_SCHEMA: int = 4
## The only level that existed before schema 2.
const FIRST_LEVEL_ID: String = "arctic_fox"
## Schema 3: chip-size upgrades became tools. Old upgrade id -> tool upgrades
## it now grants. Everyone already had the ice pick for free, so every older
## save gets the toothpick-to-ice-pick tools.
const STARTER_TOOL_UPGRADES: PackedStringArray = ["tool_spoon", "tool_chisel", "tool_ice_pick"]
## Schema 4 (the deep pit): the old pit's ice and finds can't be carried
## over, so these sections are dropped and a new pit (new seed) is dug.
const DEEP_PIT_DROPPED: PackedStringArray = ["ice", "specimen", "machines", "rappel"]
## Mixed into the old seed for the new pit's seed.
const DEEP_PIT_SALT: int = 0x0DEE
## Level order before schema 3 (saves stored the level as a position in it).
const OLD_LEVEL_ORDER: PackedStringArray = ["arctic_fox", "penguin_pair", "treasure_chest",
		"sabre_tooth_cat", "crashed_satellite", "leprechaun", "woolly_mammoth", "ufo"]
const OLD_TOOL_UPGRADES: Dictionary[String, String] = {
	"steel_pickaxe": "tool_steel_pickaxe",
	"power_chisel": "tool_power_chisel",
	"jackhammer": "tool_jackhammer",
	"thermal_drill": "tool_thermal_drill",
	"plasma_cutter": "tool_plasma_cutter",
}


## Returns the data upgraded to CURRENT_SCHEMA, or {} if it cannot be read.
static func migrate(data: Dictionary) -> Dictionary:
	var version: int = data.get("schema_version", 0)
	if version > CURRENT_SCHEMA:
		return {}  # saved by a newer game version
	if version == 0:
		data = _migrate_0_to_1(data)
		version = 1
	if version == 1:
		data = _migrate_1_to_2(data)
		version = 2
	if version == 2:
		data = _migrate_2_to_3(data)
		version = 3
	if version == 3:
		data = _migrate_3_to_4(data)
		version = 4
	return data


## Version 0 = development saves from before the header existed: the service
## sections sat at the top level. Version 1 nests them under "sections".
static func _migrate_0_to_1(data: Dictionary) -> Dictionary:
	var sections: Dictionary = {}
	for key: Variant in data:
		sections[key] = data[key]
	return {"schema_version": 1, "game_version": "pre-1", "saved_at": "", "sections": sections}


## Version 1 = the first prototype: one level (the fox), no progression
## section. Version 2 adds levels + compendium. A fox freed in a v1 save must
## count as found, otherwise the next level stays locked (BUGS B-003).
static func _migrate_1_to_2(data: Dictionary) -> Dictionary:
	var sections: Dictionary = data.get("sections", {})
	if not sections.has("progression"):
		var records: Dictionary = {}
		var specimen: Dictionary = sections.get("specimen", {})
		if specimen.get("freed", false):
			var condition: float = specimen.get("condition", 0.0)
			records[FIRST_LEVEL_ID] = {"best_condition": condition, "times_freed": 1, "first_freed": "before levels existed"}
		sections["progression"] = {"current": 0, "records": records}
	data["sections"] = sections
	data["schema_version"] = 2
	return data


## Version 2 had one free Ice Pick and chip-size upgrades (Sharpened Pick,
## Steel Pickaxe, ...). Version 3 has the tool ladder (DECISIONS "Tool ladder"): keep
## the Ice Pick (and the cheaper tools) and turn owned size upgrades into the
## matching tools. "sharpened_pick" is dropped (no matching tool).
## Schema 3 also has 12 levels (bone and fish before the fox), so the saved
## level is stored by find id ("current_id") instead of by position.
static func _migrate_2_to_3(data: Dictionary) -> Dictionary:
	var sections: Dictionary = data.get("sections", {})
	var progression: Dictionary = sections.get("progression", {})
	var old_index: int = progression.get("current", 0)
	progression.erase("current")
	progression["current_id"] = OLD_LEVEL_ORDER[clampi(old_index, 0, OLD_LEVEL_ORDER.size() - 1)]
	sections["progression"] = progression
	var upgrades: Dictionary = sections.get("upgrades", {})
	var old: PackedStringArray = upgrades.get("owned", PackedStringArray())
	var owned: PackedStringArray = STARTER_TOOL_UPGRADES.duplicate()
	for id: String in old:
		var mapped: String = OLD_TOOL_UPGRADES.get(id, id)
		if mapped != "sharpened_pick" and not owned.has(mapped):
			owned.append(mapped)
	upgrades["owned"] = owned
	sections["upgrades"] = upgrades
	data["sections"] = sections
	data["schema_version"] = 3
	return data


## Version 3 pits were 23.5 m deep with a straight rim. Version 4 pits are
## much deeper and widen going down, so the old ice (and the finds, ladders and
## ropes in it) no longer fit: they are dropped and a new pit of the same size
## is dug. Money, upgrades, the pack, the collection, letters and the village
## are kept (DECISIONS "Deep pit").
static func _migrate_3_to_4(data: Dictionary) -> Dictionary:
	var sections: Dictionary = data.get("sections", {})
	if sections.has("pit"):
		for key: String in DEEP_PIT_DROPPED:
			sections.erase(key)
		var pit: Dictionary = sections["pit"]
		var old_seed: int = pit.get("seed", 1)
		pit["seed"] = maxi(1, (old_seed ^ DEEP_PIT_SALT) & 0x7FFFFFFF)
		sections["pit"] = pit
	data["sections"] = sections
	data["schema_version"] = 4
	return data
