extends TestCase
## The game viewer page (tools/game_viewer.gd): it holds everything in data/,
## and its gap checks find a planted gap and leave a sound price alone.
## The real data's gaps never fail a test: they are hints for the designer.


func _config() -> GameViewerConfig:
	return load(GameViewerConfig.PATH) as GameViewerConfig


# The upgrade ids flagged under the gap called `title`.
func _flagged(data: GameViewerData, title: String) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	for gap: Dictionary in GameViewerChecks.new(data, _config()).run():
		if gap["title"] == title:
			for item: Dictionary in gap["items"]:
				out.append(str(item["id"]))
	return out


func _planted(id: StringName, cost: int, depth: float) -> UpgradeDefinition:
	var def: UpgradeDefinition = UpgradeDefinition.new()
	def.id = id
	def.display_name = String(id)
	def.cost = cost
	def.min_depth = depth
	return def


func test_page_holds_all_the_data() -> void:
	var data: GameViewerData = GameViewerData.new()
	var all: Dictionary = data.collect()
	check_eq((all["layers"] as Array).size(), data.pit.layers.size(), "every layer")
	check_eq((all["finds"] as Array).size(), ResourceCatalog.load_all("res://data/specimens").size(), "every find")
	var placed: int = 0
	for category: Dictionary in all["categories"]:
		placed += (category["cells"] as Dictionary).size()
	var sold: int = data.upgrades.filter(func(d: UpgradeDefinition) -> bool: return not d.hidden).size()
	check_eq(placed, sold, "every shop upgrade has a place in a tree")
	check(data.upgrades.any(func(d: UpgradeDefinition) -> bool: return d.hidden), "cave upgrades are read too")
	var parsed: Variant = JSON.parse_string(JSON.stringify(all))
	check(parsed is Dictionary, "the data is valid JSON")


func test_page_template_has_a_slot_for_the_data() -> void:
	var steps: GDScript = load("res://tools/game_viewer/game_viewer_steps.gd") as GDScript
	var constants: Dictionary = steps.get_script_constant_map()
	var page: String = FileAccess.get_file_as_string(str(constants["PAGE"]))
	check_eq(page.count(str(constants["SLOT"])), 1, "one slot")


func test_layers_and_prices() -> void:
	var data: GameViewerData = GameViewerData.new()
	check_eq(data.layer_at(0.0), 0, "the surface is the first layer")
	check_eq(data.layer_at(data.layer_top(2) + 0.01), 2, "just inside the third layer")
	check_eq(data.price_layer(1), 0, "a player with nothing digs the first layer")
	check_eq(data.price_layer(100000000), data.pit.layers.size() - 1, "a rich player digs the last one")
	check_near(data.pack_at(1), data.inventory.base_pack_capacity, 0.001, "no pack upgrade costs under $1")
	check(data.pack_at(100000000) > data.pack_at(1000), "pack upgrades count once they are affordable")


func test_flags_a_price_out_of_step_with_its_depth() -> void:
	var data: GameViewerData = GameViewerData.new()
	var top: float = data.layer_top(2)
	data.upgrades.append(_planted(&"too_dear", 100000000, top))
	data.upgrades.append(_planted(&"too_cheap", 1, data.layer_top(5)))
	var fair_cost: int = 0
	for def: UpgradeDefinition in data.upgrades:
		if def.unlocks_tool != &"" and data.price_layer(def.cost) == 2:
			fair_cost = def.cost
	data.upgrades.append(_planted(&"fair", fair_cost, top))
	var dear: PackedStringArray = _flagged(data, "Too expensive for the depth that unlocks them")
	var cheap: PackedStringArray = _flagged(data, "Too cheap for the depth that unlocks them")
	check(dear.has("too_dear") and not cheap.has("too_dear"), "a dear upgrade is flagged as dear")
	check(cheap.has("too_cheap") and not dear.has("too_cheap"), "a cheap upgrade is flagged as cheap")
	check(not dear.has("fair") and not cheap.has("fair"), "a fair price is left alone")


func test_flags_a_missing_link() -> void:
	var data: GameViewerData = GameViewerData.new()
	var lost: UpgradeDefinition = _planted(&"lost", 100, 0.0)
	lost.requires = &"no_such_upgrade"
	check(_flagged(data, "Can't be reached in the game").is_empty(), "the real data has no broken links")
	data.upgrades.append(lost)
	check(_flagged(data, "Can't be reached in the game").has("lost"), "a missing requirement is flagged")


func test_letters_name_the_right_depth() -> void:
	check(_flagged(GameViewerData.new(), "Letters name the wrong depth").is_empty(), "every letter's depth is inside its layer")


func test_reads_the_depth_in_a_letter() -> void:
	check_near(GameViewerChecks.depth_in_text("in the blue ice, eight metres or so down."), 8.0, 0.001, "a number word")
	check_near(GameViewerChecks.depth_in_text("twenty-five metres or more"), 25.0, 0.001, "a two-part number")
	check_near(GameViewerChecks.depth_in_text("about 12.5 metres."), 12.5, 0.001, "digits")
	check_near(GameViewerChecks.depth_in_text("sixty winters back"), -1.0, 0.001, "no depth")
