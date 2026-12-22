extends TestCase
## Placing is the same for everything in the build menu (Avery, 2026-12-21):
## picking a card shows its blueprint where you look, a click places it, ice
## from the pack builds it. And hole covers open and close with E (B-053).

var level: Node3D = null
var player: PlayerController = null
var placer: AutomationPlacer = null
var plans: BlueprintService = null
var terrain: PitTerrain = null


func before_each() -> void:
	SaveService.save_dir = "user://test_saves"
	SaveService.delete_save()
	PitLaunch.new_pit_size = 0
	level = (load("res://levels/pit_site.tscn") as PackedScene).instantiate() as Node3D
	tree.root.add_child(level)
	await wait_for_loading_screen(level)
	plans = GameSession.blueprints
	terrain = GameSession.ice.block as PitTerrain
	player = level.find_children("*", "PlayerController", true, false)[0] as PlayerController
	placer = level.find_children("*", "AutomationPlacer", true, false)[0] as AutomationPlacer
	for id: StringName in [&"ice_robot", &"ice_hopper", &"conveyor_line", &"trading_chute", &"support_beams",
			&"rappel_hooks", &"ice_compactor", &"lampposts", &"hole_covers", &"rim_bridge", &"decor_snowmen"]:
		GameSession.upgrades.host_unlock(id)
	GameSession.economy.host_add_money(100000, &"test")


func after_each() -> void:
	SaveService.delete_save()
	level.queue_free()
	await wait_frames(2)


# A spot on the ice inside the rim, away from the camp deck.
func _ice_spot() -> Vector3:
	var pit: PitConfig = GameSession.pit.config
	var c: Vector2 = PitOutline.centre(pit)
	var r: float = PitOutline.radius_at(pit, PI * 0.5) - 5.0
	return terrain.to_global(Vector3(c.x, terrain.surface_y(), c.y + r))


# Digs a hole `radius` wide and `depth` deep at `at`.
func _dig(at: Vector3, radius: float, depth: float) -> void:
	var top: Vector3 = terrain.to_local(at)
	var y: float = radius * 0.5
	while y < depth:
		var hole: CarveOp = CarveOp.create(top + Vector3.DOWN * y, radius, 0.0, 0, 0.0, 0.0)
		hole.tier = CarveOp.ROBOT_TIER
		GameSession.ice.host_machine_carve(hole)
		y += radius * 0.5
	terrain.rebuild_all_now()


# Stands the player at `feet` looking at `target`.
func _stand(feet: Vector3, target: Vector3) -> void:
	player.set_physics_process(false)
	player.global_position = feet
	player.rotation = Vector3(0.0, atan2(feet.x - target.x, feet.z - target.z), 0.0)
	player.camera.look_at(target)
	await wait_frames(2)
	await tree.physics_frame
	await tree.physics_frame


func test_every_build_menu_card_starts_a_blueprint_that_follows_the_mouse() -> void:
	var ui: PitSiteUi = level.get_node("Ui") as PitSiteUi
	var spot: Vector3 = _ice_spot()
	await _stand(spot + Vector3(0.0, 0.05, -3.0), spot)
	var cards: Array[Dictionary] = ui.build_menu._entries.duplicate()
	cards.append_array((level.get_node("Building") as PitSiteBuilding).decor_menu._entries)
	var checked: int = 0
	for card: Dictionary in cards:
		var id: StringName = card["id"]
		if id == &"decor" or not (card["owned"] as Callable).call():
			continue
		placer.stop()
		if card.has("pick"):
			(card["pick"] as Callable).call()
		else:
			placer.start(AutomationPlacer.KEYS[card["action"]])
		check(placer.mode() != &"", "%s: picking the card starts placing" % id)
		if placer.mode() == AutomationPlacer.BELT:
			continue  # belts have their own preview (test_belt_direction)
		check(plans.kind(placer.mode()) != null, "%s is built from a blueprint" % id)
		placer._show_preview()
		check(placer.ghost().visible, "%s: its blueprint shows" % id)
		checked += 1
	check(checked >= 11, "checked every kind (%d)" % checked)


func test_a_lamppost_goes_where_you_click_and_is_built_with_ice() -> void:
	var spot: Vector3 = _ice_spot()
	await _stand(spot + Vector3(0.0, 0.05, -3.0), spot)
	placer.start(&"lamppost")
	placer._show_preview()
	var first: Vector3 = placer.ghost().global_position
	check(first.distance_to(spot) < 0.5, "the outline stands where you look (%.2f m off)" % first.distance_to(spot))
	player.camera.look_at(spot + Vector3(1.5, 0.0, 0.0))
	placer._show_preview()
	check(placer.ghost().global_position.distance_to(first) > 1.0, "it follows the mouse")
	placer.click()
	placer.click()
	check_eq(plans.blueprints.size(), 1, "one blueprint, a second click on the same spot adds none")
	check_eq(GameSession.building.pieces.size(), 0, "not built yet")
	var id: int = plans.blueprints[0]["id"]
	plans.request_fill(id)
	check_eq(GameSession.building.pieces.size(), 0, "an empty pack builds nothing")
	GameSession.inventory.host_add_ice(Net.local_peer_id(), 60.0)
	plans.request_fill(id)
	check_eq(GameSession.building.count(&"lamppost"), 1, "ice from the pack builds it")
	check_near(GameSession.inventory.get_litres(Net.local_peer_id()), 60.0 - plans.kind(&"lamppost").litres, 0.01, "and uses that ice")


func test_a_ladder_stands_at_the_foot_of_the_wall_you_look_at() -> void:
	var spot: Vector3 = _ice_spot()
	_dig(spot, 1.6, 4.0)
	await _stand(spot + Vector3(0.0, 0.1, -2.2), spot + Vector3(0.0, -2.0, 1.4))
	placer.start(&"ladder")
	placer.click()
	check_eq(plans.blueprints.size(), 1, "placed: %s" % placer.problem())
	plans.host_finish_all()
	check_eq(GameSession.machines.ladders.size(), 1, "built")
	var foot: Vector3 = GameSession.machines.ladders[0]["pos"]
	check(spot.y - foot.y > 2.5, "its foot is at the bottom of the hole (%.1f m down)" % (spot.y - foot.y))


func test_a_cover_lies_over_the_hole_you_look_into_and_e_opens_and_closes_it() -> void:
	var building: BuildingService = GameSession.building
	var spot: Vector3 = _ice_spot()
	await _stand(spot + Vector3(0.0, 0.05, -2.0), spot)
	placer.start(&"hole_cover")
	placer._show_preview()
	check(placer.problem() != "", "flat ice: red, with the reason")
	placer.click()
	check(plans.blueprints.is_empty(), "and it can't be placed")
	_dig(spot, 1.0, 3.0)
	await _stand(spot + Vector3(0.0, 0.05, -2.0), spot)
	placer.start(&"hole_cover")
	placer._show_preview()
	check_eq(placer.problem(), "", "over the hole it fits")
	placer.click()
	placer.stop()
	plans.host_finish_all()
	check_eq(building.pieces.size(), 1, "built")
	if building.pieces.is_empty():
		return
	var pos: Vector3 = building.pieces[0]["pos"]
	check(Vector2(pos.x - spot.x, pos.z - spot.z).length() < 0.4 and absf(pos.y - spot.y) < 0.4, "over the hole, at its rim (%s)" % (pos - spot))
	await _stand(spot + Vector3(0.0, 0.05, -2.0), pos)
	for look: Vector3 in [pos, pos + Vector3(0.0, 1.2, 1.2)]:  # the hole, then the raised planks
		player.camera.look_at(pos)
		await _frames_of_physics()
		_press_e()
		await _frames_of_physics()
		check(building.pieces[0]["open"] as bool, "E opens it")
		player.camera.look_at(look)
		await _frames_of_physics()
		_press_e()
		await _frames_of_physics()
		check(not (building.pieces[0]["open"] as bool), "E closes it again, looking at %s" % (look - pos))
	player.camera.look_at(pos)
	await _frames_of_physics()
	placer.cancel_in_view()
	check(building.pieces.is_empty(), "X takes it down")


func test_a_bridge_starts_at_the_deck_and_x_takes_it_down() -> void:
	var pit: PitConfig = GameSession.pit.config
	await _stand(Vector3(1.0, pit.deck_height, 1.0), Vector3(12.0, 0.0, 1.0))
	placer.start(&"bridge")
	placer.click()
	placer.stop()
	plans.host_finish_all()
	check_eq(GameSession.building.count(&"bridge"), 1, "built")
	if GameSession.building.pieces.is_empty():
		return
	var start: Vector3 = GameSession.building.pieces[0]["pos"]
	check_near(start.x, pit.camp_size.x * 0.5, 0.01, "from the deck's edge")
	await _stand(start + Vector3(-0.3, 0.0, 0.0), start + Vector3(2.0, 0.0, 0.0))
	placer.cancel_in_view()
	check_eq(GameSession.building.count(&"bridge"), 0, "X takes it down")


func _frames_of_physics() -> void:
	for i: int in 3:
		await tree.physics_frame


func _press_e() -> void:
	var press: InputEventAction = InputEventAction.new()
	press.action = InputActions.INTERACT
	press.pressed = true
	player.interactor._unhandled_input(press)
