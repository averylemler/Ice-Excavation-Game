extends TestCase
## Ice Robots, Hoppers and the conveyor lines: robots bore straight down and
## leave a shell of ice around finds, launched ice lands in the nearest
## hopper, hoppers feed belts to Block Compactors, Trading Chutes or the bear
## shop, there can be several lines, and it all saves (old saves too). See
## DECISIONS "Pit automation", "Many conveyor systems".

var level: Node3D = null
var robots: RobotService = null
var hopper: HopperService = null
var conveyor: ConveyorService = null
var blueprints: BlueprintService = null
var terrain: PitTerrain = null


func before_each() -> void:
	SaveService.save_dir = "user://test_saves"
	SaveService.delete_save()
	level = (load("res://levels/pit_site.tscn") as PackedScene).instantiate() as Node3D
	tree.root.add_child(level)
	await wait_frames(3)
	GameSession.pit.host_start_pit(4242)
	robots = GameSession.robots
	hopper = GameSession.hopper
	conveyor = GameSession.conveyor
	blueprints = GameSession.blueprints
	terrain = level.find_children("*", "PitTerrain", true, false)[0] as PitTerrain
	await wait_for_loading_screen(level)


func after_each() -> void:
	SaveService.delete_save()
	level.queue_free()
	await wait_frames(2)


# A robot's number (dig_y, bin, top) as a float.
func _rf(key: String, index: int = 0) -> float:
	var value: float = robots.robots[index][key]
	return value


# A dictionary's number or bool as a float.
func _d(data: Dictionary, key: String) -> float:
	var value: Variant = data[key]
	return 1.0 if value is bool and value else (0.0 if value is bool else value as float)


func _unlock_all() -> void:
	for id: StringName in [&"ice_robot", &"ice_hopper", &"conveyor_line", &"ice_robot_2", &"trading_chute"]:
		GameSession.upgrades.host_unlock(id)


# World point on the surface `out` metres from the pit's centre (negative =
# inside) toward the -x side (away from the boardwalk and the camp).
func _from_centre(out: float, angle: float = PI) -> Vector3:
	var pit: PitConfig = GameSession.pit.config
	var c: Vector2 = PitOutline.centre(pit)
	var r: float = PitOutline.radius_at(pit, angle) + out
	return terrain.to_global(Vector3(c.x + cos(angle) * r, terrain.surface_y(), c.y + sin(angle) * r))


# Places a robot's blueprint (checks the upgrade, the count and the spot) and builds it.
func _place_robot(at: Vector3) -> void:
	blueprints.request_place(&"robot", at, at, 0.0)
	blueprints.host_finish_all()


func test_robot_needs_the_upgrade_and_bores_straight_down() -> void:
	var aim: Vector3 = _from_centre(-4.0)
	_place_robot(aim)
	check_eq(robots.robots.size(), 0, "no robot before buying one")
	GameSession.upgrades.host_unlock(&"ice_robot")
	_place_robot(aim)
	check_eq(robots.robots.size(), 1, "robot placed")
	_place_robot(_from_centre(-8.0))
	check_eq(robots.robots.size(), 1, "only one robot with one robot upgrade")
	var top: float = _rf("dig_y")
	robots.host_dig_now(10)
	check_near(top - _rf("dig_y", 0), 10.0 * robots.config.bite_depth, 0.01, "10 bites deep")
	check(_rf("bin", 0) > 100.0, "the bin holds the ice it dug")
	var spot: Vector2 = robots.robots[0]["spot"]
	check(terrain.sample(Vector3(spot.x, top - 1.0, spot.y)) > 0.0, "the bore is open air")
	check(terrain.sample(Vector3(spot.x + robots.config.bore_radius + 0.3, top - 1.0, spot.y)) < 0.0, "ice beside the bore")
	GameSession.upgrades.host_unlock(&"ice_robot_2")
	_place_robot(_from_centre(-8.0))
	check_eq(robots.robots.size(), 2, "second robot after the second robot upgrade")


func test_robot_refuses_the_rim_and_the_camp() -> void:
	GameSession.upgrades.host_unlock(&"ice_robot")
	_place_robot(_from_centre(-0.2))
	check_eq(robots.robots.size(), 0, "not at the rim")
	_place_robot(Vector3.ZERO)  # the camp deck's centre
	check_eq(robots.robots.size(), 0, "not under the camp deck")


func test_robot_digs_around_a_find_and_leaves_its_shell() -> void:
	GameSession.upgrades.host_unlock(&"ice_robot")
	var specimens: SpecimenService = GameSession.specimen
	var target: int = -1
	for i: int in specimens.finds.size():
		var box: AABB = specimens.finds[i].bounds()
		var spot: Vector2 = Vector2(box.get_center().x, box.get_center().z)
		var depth: float = terrain.surface_y() - box.position.y
		if depth < 9.0 and RobotBore.refuse_reason(GameSession.pit.config, robots.config, spot, [] as Array[Vector2]) == "":
			target = i
			break
	check(target >= 0, "a find to dig past")
	if target < 0:
		return
	var find: Specimen = specimens.finds[target]
	var bounds: AABB = find.bounds()
	robots.host_build(terrain.to_global(Vector3(bounds.get_center().x, terrain.surface_y(), bounds.get_center().z)))
	check_eq(robots.robots.size(), 1, "robot over the find")
	var bites: int = ceili((_rf("dig_y", 0) - bounds.position.y + 1.0) / robots.config.bite_depth)
	robots.host_dig_now(bites)
	check(_rf("dig_y", 0) < bounds.position.y, "the robot went on past the find")
	check_near(specimens.condition_of(target), 100.0, 0.001, "find not damaged")
	check(find.get_exposure() <= 0.001, "the find is still covered (exposure %.3f)" % find.get_exposure())
	var shell: float = robots.config.find_shell
	var above: Vector3 = Vector3(bounds.get_center().x, bounds.end.y + shell * 0.5, bounds.get_center().z)
	check(terrain.sample(above) < 0.0, "a shell of ice stays on top of the find")
	var below: Vector3 = Vector3(bounds.get_center().x, bounds.position.y - shell - 0.6, bounds.get_center().z)
	check(terrain.sample(below) > 0.0, "the bore goes on under the find")


func test_robot_sign_stays_above_the_tripod_at_the_surface() -> void:
	# B-034: the sign sat inside the tripod (its legs covered the text) and
	# rode down the bore with the robot, out of sight.
	GameSession.upgrades.host_unlock(&"ice_robot")
	robots.host_build(_from_centre(-4.0))
	await wait_frames(2)
	var view: AutomationView = level.find_children("*", "AutomationView", true, false)[0] as AutomationView
	var tripod: Node3D = view.find_child("RobotTripod1", false, false) as Node3D
	var tag: SignTag = tripod.find_children("*", "SignTag", false, false)[0] as SignTag
	var start: float = tag.global_position.y
	var bottom: float = start - tag.backing_size().y * 0.5 - tripod.global_position.y
	check(bottom > 2.07, "the sign's bottom edge (%.2f m) is above the tripod's top" % bottom)
	robots.host_dig_now(30)
	await wait_frames(2)
	check(_rf("dig_y") < _rf("top") - 4.0, "the robot dug over 4 m down")
	check_near(tag.global_position.y, start, 0.01, "the sign stayed up at the surface")


func test_hopper_stands_outside_the_rim_and_holds_launched_ice() -> void:
	_unlock_all()
	check(blueprints.refusal(&"hopper", _from_centre(-3.0), Vector3.ZERO) != "", "not inside the pit")
	hopper.host_build(_from_centre(4.0), 0.0)
	check(hopper.placed, "hopper stands beside the pit")
	robots.host_build(_from_centre(-4.0))
	robots.host_dig_now(6)
	var bin: float = _rf("bin")
	check(bin > 50.0, "robot dug some ice")
	var money: int = GameSession.economy.get_money()
	var view: AutomationView = level.find_children("*", "AutomationView", true, false)[0] as AutomationView
	robots._process(0.0)
	robots._launch_wait[0] = 0.0
	robots._process(0.01)
	check(_rf("bin", 0) < bin, "robot launched a chunk")
	check(view.moving_count() > 0, "the chunk is flying")
	for step: int in 400:
		robots._process(0.1)
		hopper._process(0.1)
	check(_rf("bin", 0) < 1.0, "the bin was launched empty")
	check_eq(GameSession.economy.get_money(), money, "the hopper doesn't sell on its own (Avery)")
	check(hopper.litres > 50.0, "it holds the ice")
	var inventory: InventoryService = GameSession.inventory
	var peer: int = Net.local_peer_id()
	var before: float = inventory.get_litres(peer)
	hopper.request_take(1)
	check(inventory.get_litres(peer) > before, "E on the hopper fills your pack")


func test_robots_launch_to_the_nearest_hopper_with_room() -> void:
	_unlock_all()
	hopper.host_build(_from_centre(4.0), 0.0)
	hopper.host_build(_from_centre(4.0, PI * 0.5), 0.0)
	var near_first: int = hopper.host_target(_from_centre(-4.0), 10.0)
	check_eq(near_first, 0, "the hopper on the robot's side is nearest")
	hopper.host_add(hopper.config.hopper_capacity, 0.0, _from_centre(4.0))
	check_eq(hopper.host_target(_from_centre(-4.0), 10.0), 1, "a full hopper is skipped")


func test_nothing_blocks_the_camp_before_building() -> void:
	# B-023: the hidden hopper and compactor sat at the camp centre with
	# collision on, so they blocked the way from the spawn to the shop.
	await wait_frames(2)
	var yard: YardView = level.find_children("*", "YardView", true, false)[0] as YardView
	var space: PhysicsDirectSpaceState3D = (level as Node3D).get_world_3d().direct_space_state
	var query: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(4.0, 3.0, 4.0)
	query.shape = box
	query.transform = Transform3D(Basis.IDENTITY, Vector3(0.0, 1.5, 0.0))
	query.collision_mask = PhysicsLayers.WORLD
	for hit: Dictionary in space.intersect_shape(query, 32):
		var body: Node = hit["collider"]
		check(not yard.is_ancestor_of(body), "%s is not built but blocks the camp" % body.name)
	_unlock_all()
	hopper.host_build(_from_centre(4.0), 0.0)
	await wait_frames(2)
	check(yard.machine_body("h:1") != null, "a built hopper has a body")


func test_conveyor_line_feeds_the_block_compactor_for_more_money() -> void:
	_unlock_all()
	var at: Vector3 = _from_centre(4.0)
	hopper.host_build(at, 0.0)
	var out: Vector3 = (at - _from_centre(0.0)).normalized()
	out.y = 0.0
	var side: Vector3 = out.cross(Vector3.UP).normalized()
	var p1: Vector3 = at + side * 1.0
	var p2: Vector3 = p1 + side * 5.0
	var p3: Vector3 = p2 + out * 4.0
	conveyor.host_build_belt(p1, p2)
	conveyor.host_build_belt(p3, p2)  # laid backwards: still joins
	check_eq(conveyor.belts.size(), 2, "two belts")
	check(not conveyor.hopper_connected(1), "no compactor yet")
	conveyor.host_build_compactor(p3 + out * 0.8, 0.0)
	check(conveyor.hopper_connected(1), "line connected hopper -> compactor")
	hopper._process(0.0)
	check_eq(hopper.mode, HopperService.Mode.LINE, "hopper feeds the line")
	check_near(_d(conveyor.line_from("h:1"), "length"), 1.0 + 5.0 + 4.0 + 0.8, 0.5, "line length")
	check_near(conveyor.config.block_value_multiplier, 1.5, 0.001, "blocks start at 1.5x (Avery)")
	var money: int = GameSession.economy.get_money()
	hopper.host_add(conveyor.config.block_litres, conveyor.config.block_litres)  # worth 1x
	for step: int in 300:
		hopper._process(0.1)
		conveyor._process(0.1)
	check_eq(conveyor.blocks_pressed, 1, "one block pressed")
	var loose: float = conveyor.config.block_litres * GameSession.economy.get_price_per_litre()
	check_near(float(conveyor.block_dollars), loose * 1.5, 2.0, "blocks are worth 1.5x")
	check_eq(GameSession.economy.get_money(), money, "the compactor keeps its blocks (Avery: no selling on its own)")
	check_near(conveyor.blocks_litres(0), conveyor.config.block_litres, 0.01, "one block waiting")
	var inventory: InventoryService = GameSession.inventory
	conveyor.request_take_blocks(1)
	check(inventory.get_litres(Net.local_peer_id()) > 0.0, "E on the compactor puts blocks in your pack")
	var rate: float = inventory.get_best_rate(Net.local_peer_id())
	check(rate < 1.5 * 0.99, "blocks tell Bearville their real ice layer, not the price bonus (%.2f)" % rate)


func test_block_price_upgrades_raise_the_multiplier() -> void:
	_unlock_all()
	var base: float = conveyor._block_multiplier()
	GameSession.upgrades.host_unlock(&"hydraulic_press")
	GameSession.upgrades.host_unlock(&"block_polisher")
	GameSession.upgrades.host_unlock(&"block_engraver")
	check_near(conveyor._block_multiplier(), base + 0.2 + 0.3 + 0.4, 0.001, "press, polisher and engraver add up")


func test_two_lines_and_a_trading_chute_sell_blocks() -> void:
	# Avery: several conveyor systems; the Trading Chute sells what a belt brings.
	_unlock_all()
	for k: int in 2:
		var angle: float = PI + 0.5 * k
		var h: Vector3 = _from_centre(4.0, angle)
		var c: Vector3 = _from_centre(9.0, angle)
		var t: Vector3 = _from_centre(14.0, angle)
		hopper.host_build(h, 0.0)
		conveyor.host_build_compactor(c, 0.0)
		conveyor.host_build_chute(t, 0.0)
		var hc: Vector3 = (c - h).normalized()
		conveyor.host_build_belt(h + hc * 1.2, c - hc * 0.9)
		conveyor.host_build_belt(c + hc * 0.9, t - hc * 0.9)
	var connected: int = 0
	for line: Dictionary in conveyor.lines:
		connected += 1 if line["connected"] else 0
	check_eq(connected, 4, "two hopper lines and two block lines")
	var money: int = GameSession.economy.get_money()
	for i: int in 2:
		var spot: Vector3 = hopper.hoppers[i]["pos"]
		hopper.host_add(conveyor.config.block_litres, conveyor.config.block_litres, spot)
	for step: int in 600:
		hopper._process(0.1)
		conveyor._process(0.1)
	check_eq(conveyor.blocks_pressed, 2, "each compactor pressed a block")
	check(conveyor.chute_dollars > 0 and GameSession.economy.get_money() > money, "the chutes sold the blocks")


func test_a_belt_can_run_to_the_bear_shop_at_the_pit_edge() -> void:
	_unlock_all()
	var shop: Vector3 = conveyor.store_pos
	check(shop != Vector3.INF, "the conveyor knows where the shop is")
	var pit: PitConfig = GameSession.pit.config
	var local: Vector3 = terrain.to_local(shop)
	check(PitOutline.distance(pit, local.x, local.z) > 1.0, "the shop stands outside the rim (Avery)")
	var away: Vector3 = Vector3(shop.x, 0.0, shop.z).normalized()
	var side: Vector3 = away.cross(Vector3.UP)
	var at: Vector3 = shop + side * 7.0
	hopper.host_build(at, 0.0)
	conveyor.host_build_belt(at - side * 1.3, shop + side * 1.4)
	check(conveyor.hopper_connected(1), "the line runs to the shop")
	var money: int = GameSession.economy.get_money()
	hopper.host_add(100.0, 100.0, at)
	for step: int in 400:
		hopper._process(0.1)
		conveyor._process(0.1)
	check(GameSession.economy.get_money() > money, "the shop bought the ice that rode in")


func test_automation_is_saved_and_old_saves_still_load() -> void:
	_unlock_all()
	hopper.host_build(_from_centre(4.0), 0.0)
	conveyor.host_build_compactor(_from_centre(9.0), 0.0)
	robots.host_build(_from_centre(-4.0))
	robots.host_dig_now(5)
	conveyor.host_build_belt(_from_centre(5.0), _from_centre(5.0) + Vector3(0.0, 0.0, 3.0))
	var depth: float = _rf("dig_y")
	var sections: Dictionary = SaveService.build_save_data()["sections"]
	check(sections.has("robots") and sections.has("hopper") and sections.has("conveyor"), "saved sections")
	robots.reset_for_new_pit()
	hopper.reset_for_new_pit()
	conveyor.reset_for_new_pit()
	check_eq(robots.robots.size(), 0, "cleared")
	hopper.load_snapshot(sections["hopper"] as Dictionary)
	conveyor.load_snapshot(sections["conveyor"] as Dictionary)
	robots.load_snapshot(sections["robots"] as Dictionary)
	check_eq(robots.robots.size(), 1, "robot back")
	check_near(_rf("dig_y"), depth, 0.001, "robot depth back")
	check(hopper.placed, "hopper back")
	check_eq([conveyor.belts.size(), conveyor.compactors.size()], [1, 1], "belt and compactor back")
	# A save from before many machines: one hopper, one compactor.
	hopper.load_snapshot({"placed": true, "pos": _from_centre(4.0), "yaw": 0.0, "mode": 0, "litres": 120.0, "value": 120.0})
	conveyor.load_snapshot({"belts": [], "compactor": true, "pos": _from_centre(9.0), "yaw": 0.0,
		"litres": 50.0, "value": 50.0, "stock": 400.0, "stock_value": 400.0})
	check_eq(hopper.hoppers.size(), 1, "the old hopper is built")
	check_near(hopper.litres, 120.0, 0.01, "with its ice")
	check_eq(conveyor.compactors.size(), 1, "the old compactor is built")
	check_near(conveyor.blocks_litres(0), 400.0, 0.01, "with its blocks")


func test_line_trace_follows_belts_either_way_round() -> void:
	var belts: Array[Dictionary] = [
		{"a": Vector3(5.0, 0.0, 0.0), "b": Vector3(1.0, 0.0, 0.0)},  # laid backwards
		{"a": Vector3(5.0, 0.0, 0.0), "b": Vector3(5.0, 0.0, 4.0)},
		{"a": Vector3(20.0, 0.0, 0.0), "b": Vector3(25.0, 0.0, 0.0)},  # not in the line
	]
	var sinks: Array[Dictionary] = [{"key": "c:1", "pos": Vector3(5.0, 0.0, 5.0), "reach": 1.4}]
	var line: Dictionary = AutomationLine.trace_from(Vector3.ZERO, 1.6, belts, sinks, 0.3)
	check(_d(line, "connected") > 0.5, "connected")
	check_eq(line["sink"], "c:1", "to the compactor")
	check_eq((line["belts"] as Array).size(), 2, "two belts in the line")
	check_near(_d(line, "length"), 1.0 + 4.0 + 4.0 + 1.0, 0.01, "length")
	var open: Dictionary = AutomationLine.trace_from(Vector3.ZERO, 1.6, belts, [] as Array[Dictionary], 0.3)
	check(_d(open, "connected") < 0.5, "not connected without a compactor")
