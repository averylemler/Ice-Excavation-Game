extends TestCase
## Plays the core loop through the real level and services, like a player
## would: chip -> pack -> sell -> buy upgrade -> free the fox -> save/load.

var level: Node3D = null


func before_each() -> void:
	SaveService.save_dir = "user://test_saves"
	SaveService.delete_save()
	level = (load("res://levels/dig_site.tscn") as PackedScene).instantiate() as Node3D
	tree.root.add_child(level)
	await wait_frames(3)
	# These tests were written for the fox's 1.5 m block (level 3 since the bone and fish).
	GameSession.progression.host_unlock_all()
	GameSession.progression.request_start_level(GameSession.progression.index_of(&"arctic_fox"))
	await wait_frames(2)


func after_each() -> void:
	SaveService.delete_save()
	level.queue_free()
	await wait_frames(2)


## Aims at the top face of the block from above and swings, like ToolUser does.
func _chip(x: float, z: float) -> void:
	var block: IceBlock = GameSession.ice.block as IceBlock
	var top: Vector3 = block.to_global(Vector3(x, block.volume.block_size.y, z))
	GameSession.ice.request_carve(top, Vector3.DOWN, &"toothpick")


func test_single_player_is_host() -> void:
	check(Net.is_host(), "single-player runs as host")
	check_eq(Net.local_peer_id(), 1, "host peer id is 1")


func test_ice_has_collision_from_above() -> void:
	await wait_frames(2)
	var block: IceBlock = GameSession.ice.block as IceBlock
	var from: Vector3 = block.to_global(Vector3(0.3, 3.0, 0.3))
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 5.0, PhysicsLayers.ICE)
	var hit: Dictionary = level.get_world_3d().direct_space_state.intersect_ray(query)
	check(not hit.is_empty(), "ray from above hits the ice (faces point outward)")
	if not hit.is_empty():
		var pos: Vector3 = hit["position"]
		check_near(pos.y, block.global_position.y + 1.5, 0.05, "hits the top face")


func test_chip_fills_pack_then_sell() -> void:
	_chip(0.4, 0.4)
	var litres: float = GameSession.inventory.get_litres(1)
	check(litres > 0.02, "a toothpick chip puts ice in the pack (got %.2f L)" % litres)
	await tree.create_timer(0.35).timeout
	_chip(0.9, 0.9)
	check(GameSession.inventory.get_litres(1) > litres, "second chip adds more")
	GameSession.inventory.host_add_ice(1, 10.0)
	var before: float = GameSession.inventory.get_litres(1)
	GameSession.economy.request_sell()
	var price: float = GameSession.economy.get_price_per_litre()
	check_eq(GameSession.economy.get_money(), floori(before * price), "sold at $%.2f per litre" % price)
	check(GameSession.inventory.get_litres(1) < 1.0, "pack emptied")


func test_cooldown_blocks_spam() -> void:
	_chip(0.4, 0.4)
	var after_one: int = GameSession.ice.total_carves
	_chip(0.6, 0.6)
	check_eq(GameSession.ice.total_carves, after_one, "second swing inside the cooldown is ignored")


func test_full_pack_blocks_carving() -> void:
	GameSession.inventory.host_add_ice(1, 9999.0)
	check(GameSession.inventory.is_full(1), "pack is full")
	var before: int = GameSession.ice.total_carves
	_chip(0.4, 0.4)
	check_eq(GameSession.ice.total_carves, before, "no carving with a full pack")


func test_buy_spoon_makes_chips_bigger() -> void:
	var sizes: Array[float] = []
	GameSession.ice.carve_applied.connect(func(op: CarveOp, _r: IceCarveResult, _p: int) -> void: sizes.append(op.radius))
	check(not GameSession.upgrades.owns_tool(&"spoon"), "spoon not owned at the start")
	GameSession.ice.request_carve(GameSession.ice.block.to_global(Vector3(0.3, 1.5, 0.3)), Vector3.DOWN, &"spoon")
	check(sizes.is_empty(), "host refuses a tool the team doesn't own")
	var spoon: UpgradeDefinition = GameSession.upgrades.get_tool_upgrade(&"spoon")
	GameSession.upgrades.request_buy(spoon.id)
	check(not GameSession.upgrades.owns_tool(&"spoon"), "can't buy without money")
	GameSession.economy.host_add_money(spoon.cost, &"cheat")
	GameSession.upgrades.request_buy(spoon.id)
	check(GameSession.upgrades.owns_tool(&"spoon"), "bought")
	check_eq(GameSession.economy.get_money(), 0, "cost $%d" % spoon.cost)
	GameSession.ice.request_carve(GameSession.ice.block.to_global(Vector3(0.3, 1.5, 0.3)), Vector3.DOWN, &"spoon")
	check_eq(sizes.size(), 1, "spoon carves once owned")
	if sizes.size() == 1:
		check(sizes[0] > ToolCatalog.get_tool(&"toothpick").brush_radius, "spoon chips are bigger than toothpick chips")


func test_player_switches_to_new_tool_and_back() -> void:
	var player: PlayerController = level.find_child("1", true, false) as PlayerController
	check(player != null, "found the local player")
	if player == null:
		return
	check_eq(player.tool_user.tool.id, &"toothpick", "starts with the toothpick")
	GameSession.economy.host_add_money(1000, &"cheat")
	GameSession.upgrades.request_buy(&"tool_spoon")
	check_eq(player.tool_user.tool.id, &"spoon", "holds the spoon right after buying it")
	player.tool_user.cycle(1)
	check_eq(player.tool_user.tool.id, &"toothpick", "wheel wraps back to the toothpick")
	check(not player.tool_user.equip(&"jackhammer"), "can't hold a tool the team doesn't own")


func test_free_the_fox() -> void:
	var specimen: SpecimenService = GameSession.specimen
	check(specimen.get_exposure_percent() < 5.0, "fox starts buried (%.1f %%)" % specimen.get_exposure_percent())
	var freed: Array[int] = []
	specimen.specimen_freed.connect(func(_d: SpecimenDefinition, _c: float, bonus: int) -> void: freed.append(bonus))
	var console: CheatConsole = level.get_node("%CheatConsole") as CheatConsole
	console.execute("specimen_reveal 95")
	check(specimen.get_exposure_percent() >= 90.0, "exposure reached (%.1f %%)" % specimen.get_exposure_percent())
	# The freed check runs on the next carve; any carve near the fox triggers it.
	_chip(0.1, 0.1)
	check(specimen.freed, "fox freed")
	check_eq(freed.size(), 1, "freed signal fired once")
	check(GameSession.economy.get_money() >= 1400, "bonus paid at near-full condition ($%d)" % GameSession.economy.get_money())


func test_hitting_the_fox_damages_it() -> void:
	var specimen: SpecimenService = GameSession.specimen
	var fox_center: Vector3 = specimen.specimen.position
	GameSession.ice.host_carve_exact(CarveOp.create(fox_center, 0.1, 0.3, 4, 1.0, 0.03))
	check(specimen.condition < 100.0, "condition dropped to %.1f" % specimen.condition)


func test_chip_edge_next_to_fox_is_safe() -> void:
	var specimen: SpecimenService = GameSession.specimen
	var fox: Specimen = specimen.specimen
	# A chip whose centre is 5 cm from the fox's surface: its edge (9 cm) reaches
	# the fox, but its damaging core (30 % = 2.7 cm) does not.
	var top: Vector3 = fox.position + Vector3(0.0, 0.3, 0.0)
	var surface_y: float = top.y
	for i: int in 60:
		if fox.shape.distance(fox.transform.affine_inverse() * Vector3(top.x, surface_y, top.z)) <= 0.0:
			break
		surface_y -= 0.005
	# Rise until the centre is 5 cm from the nearest point of the fox (not just
	# 5 cm above the point below it: the curled fox's back is not flat).
	var center: Vector3 = Vector3(top.x, surface_y, top.z)
	while fox.shape.distance(fox.transform.affine_inverse() * center) < 0.05:
		center.y += 0.002
	GameSession.ice.host_carve_exact(CarveOp.create(center, 0.09, 0.25, 5, 1.0, 0.09 * 0.3))
	check_near(specimen.condition, 100.0, 0.001, "edge of the chip cleared ice without hurting the fox")


func test_low_condition_warning() -> void:
	var specimen: SpecimenService = GameSession.specimen
	var warned: Array[float] = []
	specimen.condition_low.connect(func(p: float) -> void: warned.append(p))
	var fox_center: Vector3 = specimen.specimen.position
	for i: int in 40:
		GameSession.ice.host_carve_exact(CarveOp.create(fox_center, 0.1, 0.3, 100 + i, 1.0, 0.1))
	check(specimen.condition <= 10.0, "condition dropped (%.1f)" % specimen.condition)
	check_eq(warned.size(), 1, "warned exactly once when crossing 10 %")
	check(specimen.is_condition_low(), "HUD can show it as low")


func test_pack_upgrades_chain() -> void:
	var base: float = GameSession.inventory.get_capacity()
	var ids: Array[StringName] = [&"bigger_pack_1", &"bigger_pack_2", &"bigger_pack_3"]
	var total: int = 0
	for id: StringName in ids:
		total += GameSession.upgrades.get_definition(id).cost
	GameSession.economy.host_add_money(total + 100, &"cheat")
	GameSession.upgrades.request_buy(&"bigger_pack_2")
	check(not GameSession.upgrades.is_owned(&"bigger_pack_2"), "tier II needs tier I first")
	for id: StringName in ids:
		GameSession.upgrades.request_buy(id)
		check(GameSession.upgrades.is_owned(id), "bought %s" % id)
	check_near(GameSession.inventory.get_capacity(), base * 8.0, 0.001, "three tiers = 8x capacity")
	check_eq(GameSession.economy.get_money(), 100, "paid for all three")


func test_save_and_load_restores_everything() -> void:
	_chip(0.5, 0.5)
	GameSession.economy.host_add_money(123, &"cheat")
	var ice_before: PackedFloat32Array = (GameSession.ice.block as IceBlock).volume.values.duplicate()
	var pack_before: float = GameSession.inventory.get_litres(1)
	check(SaveService.save_now(), "saved")
	# Wreck the state, then load.
	(level.call("start_new_dig"))
	GameSession.economy.host_add_money(1000, &"cheat")
	check(SaveService.load_into_session(), "loaded")
	check((GameSession.ice.block as IceBlock).volume.values == ice_before, "carved ice identical after load")
	check_eq(GameSession.economy.get_money(), 123, "money restored")
	check_near(GameSession.inventory.get_litres(1), pack_before, 0.0001, "pack restored")


func test_old_prototype_save_with_freed_fox_shows_next_dig() -> void:
	# Write a v1 save like the first prototype made: fox freed, no progression.
	var data: Dictionary = SaveService.build_save_data()
	var sections: Dictionary = data["sections"]
	sections.erase("progression")
	sections["specimen"] = {"condition": 0.0, "freed": true}
	data["schema_version"] = 1
	DirAccess.make_dir_recursive_absolute(SaveService.save_dir)
	var f: FileAccess = FileAccess.open(SaveService.save_path(), FileAccess.WRITE)
	f.store_var(data)
	f.close()
	check(SaveService.load_into_session(), "old save loads")
	check(GameSession.specimen.freed, "fox still freed")
	check_eq(GameSession.progression.current_definition().id, &"arctic_fox", "still on the fox")
	check_eq(GameSession.progression.next_index(), GameSession.progression.index_of(&"penguin_pair"), "Next dig (penguins) is available")


func test_corrupt_save_is_quarantined() -> void:
	DirAccess.make_dir_recursive_absolute(SaveService.save_dir)
	var f: FileAccess = FileAccess.open(SaveService.save_path(), FileAccess.WRITE)
	f.store_string("not a save")
	f.close()
	check(not SaveService.load_into_session(), "corrupt save not loaded")
	check(FileAccess.file_exists(SaveService.save_path() + ".bad"), "moved aside as .bad")
	DirAccess.remove_absolute(SaveService.save_path() + ".bad")


func test_tech_tree_shows_past_next_and_future_tools() -> void:
	var shop: ShopPanel = level.find_child("ShopPanel", true, false) as ShopPanel
	check(shop != null, "found the shop")
	if shop == null:
		return
	GameSession.economy.host_add_money(1000, &"cheat")
	shop.open()
	var texts: PackedStringArray = PackedStringArray()
	for node: Node in shop.find_children("*", "Label", true, false):
		if not node.is_queued_for_deletion():
			texts.append((node as Label).text)
	var all: String = "\n".join(texts)
	for expected: String in ["Toothpick", "Start tool", "Spoon", "Plasma Cutter", "Laser Cutter", "Coming later", "Steady Hands"]:
		check(all.contains(expected), "tech tree shows '%s'" % expected)
	var bought: bool = false
	for node: Node in shop.find_children("*", "Button", true, false):
		var b: Button = node as Button
		if b.text == "Buy" and not b.disabled and b.get_parent().get_child(0) is Label \
				and (b.get_parent().get_child(0) as Label).text == "Spoon":
			b.pressed.emit()
			bought = true
			break
	check(bought, "Buy button on the Spoon box")
	check(GameSession.upgrades.owns_tool(&"spoon"), "bought the spoon from the tech tree")
	shop.close()
