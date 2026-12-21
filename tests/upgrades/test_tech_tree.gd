extends TestCase
## The shop's tech tree (DECISIONS "Upgrades as a tech tree"): every upgrade
## sits in a category, the layout places every card once, one column right of
## the upgrade it needs, and the new Automation, Bearville, Museum and
## Production upgrades change the numbers they promise.

const CONFIG: TechTreeConfig = preload("res://data/tech_tree/tech_tree_config.tres")
const DIRS: PackedStringArray = ["res://data/upgrades", "res://data/upgrades/pit", "res://data/upgrades/automation", "res://data/upgrades/building"]

var level: Node3D = null


func after_each() -> void:
	if level != null:
		SaveService.delete_save()
		level.queue_free()
		await wait_frames(2)


func _all_shop_upgrades() -> Array[UpgradeDefinition]:
	var list: Array[UpgradeDefinition] = []
	for dir: String in DIRS:
		for res: Resource in ResourceCatalog.load_all(dir):
			var def: UpgradeDefinition = res as UpgradeDefinition
			if def != null and not def.hidden:
				list.append(def)
	return list


func _category(id: StringName) -> TechCategory:
	for category: TechCategory in CONFIG.categories:
		if category.id == id:
			return category
	return null


func test_eleven_categories_in_avery_order() -> void:
	var ids: PackedStringArray = PackedStringArray()
	for category: TechCategory in CONFIG.categories:
		ids.append(String(category.id))
	check_eq(",".join(ids), "tools,pack,skills,automation,production,survival,exploration,bearville,museum,trade,building", "categories")
	check_eq(_category(&"automation").branches, PackedStringArray(["Bears", "Robots"]), "automation has a bear path and a robot path")


func test_every_upgrade_has_a_category_and_path() -> void:
	for def: UpgradeDefinition in _all_shop_upgrades():
		var category: TechCategory = _category(def.category)
		check(category != null, "%s is in a known category (has '%s')" % [def.id, def.category])
		if category != null and not category.branches.is_empty():
			check(category.branches.has(def.branch), "%s is on a path of %s (has '%s')" % [def.id, category.id, def.branch])


func test_every_category_has_upgrades() -> void:
	for category: TechCategory in CONFIG.categories:
		var count: int = 0
		for def: UpgradeDefinition in _all_shop_upgrades():
			count += 1 if def.category == category.id else 0
		check(count >= 10, "%s has at least 10 upgrades (Avery, %d)" % [category.id, count])


func test_layout_places_each_card_once_right_of_its_parent() -> void:
	var all: Array[UpgradeDefinition] = _all_shop_upgrades()
	for category: TechCategory in CONFIG.categories:
		var defs: Array[UpgradeDefinition] = []
		for def: UpgradeDefinition in all:
			if def.category == category.id:
				defs.append(def)
		var layout: TechTreeLayout = TechTreeLayout.build(defs, category.branches)
		check_eq(layout.cells.size(), defs.size(), "%s: every upgrade placed" % category.id)
		var used: Dictionary[Vector2i, StringName] = {}
		for id: StringName in layout.cells:
			var cell: Vector2i = layout.cells[id]
			check(not used.has(cell), "%s: %s has its own cell" % [category.id, id])
			used[cell] = id
			check(not layout.headers.has(cell.y), "%s: %s is not on a header row" % [category.id, id])
		for link: PackedStringArray in layout.links:
			var parent: Vector2i = layout.cells[StringName(link[0])]
			var child: Vector2i = layout.cells[StringName(link[1])]
			check_eq(child.x, parent.x + 1, "%s: %s is one column right of %s" % [category.id, link[1], link[0]])
		check_eq(layout.headers.size(), category.branches.size(), "%s: a header per path" % category.id)


func test_layout_splits_paths() -> void:
	var a: UpgradeDefinition = _def(&"a", &"", "Bears", 10)
	var b: UpgradeDefinition = _def(&"b", &"a", "Bears", 20)
	var c: UpgradeDefinition = _def(&"c", &"a", "Bears", 30)
	var r: UpgradeDefinition = _def(&"r", &"elsewhere", "Robots", 5)
	var layout: TechTreeLayout = TechTreeLayout.build([a, b, c, r], PackedStringArray(["Bears", "Robots"]))
	check_eq(layout.headers, {0: "Bears", 3: "Robots"} as Dictionary[int, String], "header rows")
	check_eq(layout.cells[&"a"], Vector2i(0, 1), "a starts the bear path, level with its first child")
	check_eq(layout.cells[&"b"], Vector2i(1, 1), "b (cheaper) first")
	check_eq(layout.cells[&"c"], Vector2i(1, 2), "c under b")
	check_eq(layout.cells[&"r"], Vector2i(0, 4), "r needs an upgrade from another category, so it starts a line")
	check_eq(layout.columns, 2, "two columns")


func _def(id: StringName, requires: StringName, branch: String, cost: int) -> UpgradeDefinition:
	var def: UpgradeDefinition = UpgradeDefinition.new()
	def.id = id
	def.requires = requires
	def.branch = branch
	def.cost = cost
	return def


func test_new_upgrades_change_their_numbers() -> void:
	SaveService.save_dir = "user://test_saves"
	SaveService.delete_save()
	level = (load("res://levels/pit_site.tscn") as PackedScene).instantiate() as Node3D
	tree.root.add_child(level)
	await wait_frames(3)
	GameSession.pit.host_start_pit(4242)
	await wait_for_loading_screen(level)
	var up: UpgradeService = GameSession.upgrades
	var workers: WorkerService = GameSession.workers
	var village: VillageService = GameSession.village
	var needed: float = village.needed()
	var cost: int = workers.next_cost()
	up.host_unlock(&"recruiting_posters")
	up.host_unlock(&"fish_market")
	up.host_unlock(&"builder_sleds")
	check_eq(workers.next_cost(), roundi(cost * 0.75), "posters: bears cost 25% less")
	check_eq(workers.wage(), roundi(workers.config.daily_fee * 0.6), "fish market: 40% less pay")
	check_near(village.needed(), needed * 0.8, 0.01, "builder sleds: 20% less ice per building")
	check_near(up.get_stat(StatIds.FIND_BONUS, 1.0), 1.0, 0.0001, "no museum upgrade yet")
	up.host_unlock(&"owls_appraisal")
	check_near(up.get_stat(StatIds.FIND_BONUS, 1.0), 1.25, 0.0001, "owl pays 25% more")
	up.host_unlock(&"robot_drill_bits")
	check_near(up.get_stat(StatIds.ROBOT_DIG_SPEED, 1.0), 1.25, 0.0001, "robots 25% faster")
	up.host_unlock(&"bear_claws")
	up.host_unlock(&"bear_sledges")
	check_near(up.get_stat(StatIds.BEAR_DIG_SPEED, 1.0), 1.3, 0.0001, "bears dig 30% faster")
	check_near(up.get_stat(StatIds.BEAR_HAUL, workers.config.haul_litres), workers.config.haul_litres * 1.5, 0.001, "haulers carry 50% more")
	up.host_unlock(&"hydraulic_press")
	var base: float = GameSession.conveyor.config.block_value_multiplier if GameSession.get(&"conveyor") != null else 1.6
	check_near(up.get_stat(StatIds.BLOCK_PRICE, base), base + 0.2, 0.0001, "press adds 0.2 to the block price")


func test_shop_opens_on_every_category() -> void:
	SaveService.save_dir = "user://test_saves"
	SaveService.delete_save()
	level = (load("res://levels/pit_site.tscn") as PackedScene).instantiate() as Node3D
	tree.root.add_child(level)
	await wait_frames(3)
	GameSession.pit.host_start_pit(4242)
	await wait_for_loading_screen(level)
	var shop: ShopPanel = level.get_node("%ShopPanel") as ShopPanel
	GameSession.economy.host_add_money(1000, &"test")
	shop.open()
	for category: TechCategory in CONFIG.categories:
		shop.show_category(category.id)
		await wait_frames(1)
		var cards: Array[Node] = shop.find_children("*", "TechNodeCard", true, false)
		var count: int = 0
		for card: Node in cards:
			count += 0 if card.is_queued_for_deletion() else 1
		check_eq(count, GameSession.upgrades.get_category_definitions(category.id).size(), "%s shows a card per upgrade" % category.id)
	shop.show_category(&"tools")
	var tree_view: TechTreeView = shop.find_children("*", "TechTreeView", true, false)[0] as TechTreeView
	var spoon: TechNodeCard = tree_view.get_card(&"tool_spoon")
	check(spoon != null and spoon.state == TechNodeCard.State.READY, "the spoon can be bought")
	var chisel: TechNodeCard = tree_view.get_card(&"tool_chisel")
	check(chisel != null and chisel.state == TechNodeCard.State.LOCKED, "the chisel waits for the spoon")
	var money: int = GameSession.economy.get_money()
	GameSession.upgrades.request_buy(&"tool_spoon")
	check(GameSession.upgrades.is_owned(&"tool_spoon"), "bought")
	check_eq(GameSession.economy.get_money(), money - 35, "paid")
	chisel = tree_view.get_card(&"tool_chisel")
	check(chisel != null and chisel.state == TechNodeCard.State.READY, "the tree refreshes: chisel can be bought now")
	shop.close()
