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


func after_each() -> void:
	SaveService.delete_save()
	level.queue_free()
	await wait_frames(2)


## Aims at the top face of the block from above and swings, like ToolUser does.
func _chip(x: float, z: float) -> void:
	var block: IceBlock = GameSession.ice.block
	var top: Vector3 = block.to_global(Vector3(x, block.volume.block_size.y, z))
	GameSession.ice.request_carve(top, Vector3.DOWN, &"ice_pick")


func test_single_player_is_host() -> void:
	check(Net.is_host(), "single-player runs as host")
	check_eq(Net.local_peer_id(), 1, "host peer id is 1")


func test_ice_has_collision_from_above() -> void:
	await wait_frames(2)
	var block: IceBlock = GameSession.ice.block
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
	check(litres > 0.2, "a chip puts ice in the pack (got %.2f L)" % litres)
	await tree.create_timer(0.35).timeout
	_chip(0.9, 0.9)
	check(GameSession.inventory.get_litres(1) > litres, "second chip adds more")
	GameSession.inventory.host_add_ice(1, 10.0)
	var before: float = GameSession.inventory.get_litres(1)
	GameSession.economy.request_sell()
	check_eq(GameSession.economy.get_money(), floori(before), "sold for $1 per whole litre")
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


func test_buy_upgrade_makes_chips_bigger() -> void:
	var tool: ToolDefinition = ToolCatalog.get_tool(&"ice_pick")
	var before: float = GameSession.upgrades.get_tool_stats(tool)[StatIds.BRUSH_RADIUS]
	GameSession.upgrades.request_buy(&"sharpened_pick")
	check(not GameSession.upgrades.is_owned(&"sharpened_pick"), "can't buy without money")
	GameSession.economy.host_add_money(400, &"cheat")
	GameSession.upgrades.request_buy(&"sharpened_pick")
	check(GameSession.upgrades.is_owned(&"sharpened_pick"), "bought with $400")
	check_eq(GameSession.economy.get_money(), 0, "cost $400")
	var after: float = GameSession.upgrades.get_tool_stats(tool)[StatIds.BRUSH_RADIUS]
	check_near(after, before * 1.4, 0.0001, "chips 40 % bigger")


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
	GameSession.ice.host_carve_exact(CarveOp.create(fox_center, 0.1, 0.3, 4, 1.0))
	check(specimen.condition < 100.0, "condition dropped to %.1f" % specimen.condition)


func test_save_and_load_restores_everything() -> void:
	_chip(0.5, 0.5)
	GameSession.economy.host_add_money(123, &"cheat")
	var ice_before: PackedFloat32Array = GameSession.ice.block.volume.values.duplicate()
	var pack_before: float = GameSession.inventory.get_litres(1)
	check(SaveService.save_now(), "saved")
	# Wreck the state, then load.
	(level.call("start_new_dig"))
	GameSession.economy.host_add_money(1000, &"cheat")
	check(SaveService.load_into_session(), "loaded")
	check(GameSession.ice.block.volume.values == ice_before, "carved ice identical after load")
	check_eq(GameSession.economy.get_money(), 123, "money restored")
	check_near(GameSession.inventory.get_litres(1), pack_before, 0.0001, "pack restored")


func test_corrupt_save_is_quarantined() -> void:
	DirAccess.make_dir_recursive_absolute(SaveService.save_dir)
	var f: FileAccess = FileAccess.open(SaveService.save_path(), FileAccess.WRITE)
	f.store_string("not a save")
	f.close()
	check(not SaveService.load_into_session(), "corrupt save not loaded")
	check(FileAccess.file_exists(SaveService.save_path() + ".bad"), "moved aside as .bad")
	DirAccess.remove_absolute(SaveService.save_path() + ".bad")
