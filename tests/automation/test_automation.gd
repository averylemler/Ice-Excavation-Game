extends TestCase
## Ice Robots, the Hopper and the conveyor line: robots bore straight down and
## leave a shell of ice around finds, launched ice lands in the hopper, the
## hopper sells to the store or feeds belts to the Block Compactor, and it
## all saves. See DECISIONS "Pit automation".

var level: Node3D = null
var robots: RobotService = null
var hopper: HopperService = null
var conveyor: ConveyorService = null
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
	for id: StringName in [&"ice_robot", &"ice_hopper", &"conveyor_line", &"ice_robot_2"]:
		GameSession.upgrades.host_unlock(id)


# World point on the surface `out` metres from the pit's centre (negative =
# inside) toward the -x side (away from the boardwalk and the camp).
func _from_centre(out: float, angle: float = PI) -> Vector3:
	var pit: PitConfig = GameSession.pit.config
	var c: Vector2 = PitOutline.centre(pit)
	var r: float = PitOutline.radius_at(pit, angle) + out
	return terrain.to_global(Vector3(c.x + cos(angle) * r, terrain.surface_y(), c.y + sin(angle) * r))


func test_robot_needs_the_upgrade_and_bores_straight_down() -> void:
	var aim: Vector3 = _from_centre(-4.0)
	robots.request_place(aim)
	check_eq(robots.robots.size(), 0, "no robot before buying one")
	GameSession.upgrades.host_unlock(&"ice_robot")
	robots.request_place(aim)
	check_eq(robots.robots.size(), 1, "robot placed")
	robots.request_place(_from_centre(-8.0))
	check_eq(robots.robots.size(), 1, "only one robot with one robot upgrade")
	var top: float = _rf("dig_y")
	robots.host_dig_now(10)
	check_near(top - _rf("dig_y", 0), 10.0 * robots.config.bite_depth, 0.01, "10 bites deep")
	check(_rf("bin", 0) > 100.0, "the bin holds the ice it dug")
	var spot: Vector2 = robots.robots[0]["spot"]
	check(terrain.sample(Vector3(spot.x, top - 1.0, spot.y)) > 0.0, "the bore is open air")
	check(terrain.sample(Vector3(spot.x + robots.config.bore_radius + 0.3, top - 1.0, spot.y)) < 0.0, "ice beside the bore")
	GameSession.upgrades.host_unlock(&"ice_robot_2")
	robots.request_place(_from_centre(-8.0))
	check_eq(robots.robots.size(), 2, "second robot after the second robot upgrade")


func test_robot_refuses_the_rim_and_the_camp() -> void:
	GameSession.upgrades.host_unlock(&"ice_robot")
	robots.request_place(_from_centre(-0.2))
	check_eq(robots.robots.size(), 0, "not at the rim")
	robots.request_place(Vector3.ZERO)  # the camp deck's centre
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
	robots.request_place(terrain.to_global(Vector3(bounds.get_center().x, terrain.surface_y(), bounds.get_center().z)))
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
	# B-028: the sign sat inside the tripod (its legs covered the text) and
	# rode down the bore with the robot, out of sight.
	GameSession.upgrades.host_unlock(&"ice_robot")
	robots.request_place(_from_centre(-4.0))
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
	hopper.request_place(_from_centre(-3.0), 0.0)
	check(not hopper.placed, "not inside the pit")
	hopper.request_place(_from_centre(4.0), 0.0)
	check(hopper.placed, "hopper stands beside the pit")
	robots.request_place(_from_centre(-4.0))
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
	hopper.request_take()
	check(inventory.get_litres(peer) > before, "E on the hopper fills your pack")


func test_machines_not_placed_do_not_block_the_camp() -> void:
	# B-023: the hidden hopper and compactor sat at the camp centre with
	# collision on, so they blocked the way from the spawn to the shop.
	await wait_frames(2)
	var view: AutomationView = level.find_children("*", "AutomationView", true, false)[0] as AutomationView
	var space: PhysicsDirectSpaceState3D = (level as Node3D).get_world_3d().direct_space_state
	var query: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(4.0, 3.0, 4.0)
	query.shape = box
	query.transform = Transform3D(Basis.IDENTITY, Vector3(0.0, 1.5, 0.0))
	query.collision_mask = PhysicsLayers.WORLD
	for hit: Dictionary in space.intersect_shape(query, 32):
		var body: Node = hit["collider"]
		check(not view.is_ancestor_of(body), "%s is not placed but blocks the camp" % body.name)
	_unlock_all()
	hopper.request_place(_from_centre(4.0), 0.0)
	await wait_frames(2)
	var shape: CollisionShape3D = view.find_children("Shape", "CollisionShape3D", true, false)[0] as CollisionShape3D
	check(hopper.placed and not shape.disabled, "a placed hopper has collision")


func test_conveyor_line_feeds_the_block_compactor_for_more_money() -> void:
	_unlock_all()
	var at: Vector3 = _from_centre(4.0)
	hopper.request_place(at, 0.0)
	var out: Vector3 = (at - _from_centre(0.0)).normalized()
	out.y = 0.0
	var side: Vector3 = out.cross(Vector3.UP).normalized()
	var p1: Vector3 = at + side * 1.0
	var p2: Vector3 = p1 + side * 5.0
	var p3: Vector3 = p2 + out * 4.0
	conveyor.request_place_belt(p1, p2)
	conveyor.request_place_belt(p2 + side * 0.3, p3)  # snaps onto the first belt's end
	check_eq(conveyor.belts.size(), 2, "two belts")
	check(not conveyor.is_connected_to(hopper), "no compactor yet")
	conveyor.request_place_compactor(p3 + out * 0.8, 0.0)
	check(conveyor.is_connected_to(hopper), "line connected hopper -> compactor")
	hopper._process(0.0)
	check_eq(hopper.mode, HopperService.Mode.LINE, "hopper feeds the line")
	check_near(_d(conveyor.line, "length"), 1.0 + 5.0 + 4.0 + 0.8, 0.5, "line length")
	var money: int = GameSession.economy.get_money()
	hopper.host_add(conveyor.config.block_litres, conveyor.config.block_litres)  # worth 1x
	for step: int in 300:
		hopper._process(0.1)
		conveyor._process(0.1)
	check_eq(conveyor.blocks_pressed, 1, "one block pressed")
	var loose: float = conveyor.config.block_litres * GameSession.economy.get_price_per_litre()
	check_near(float(conveyor.block_dollars), loose * conveyor.config.block_value_multiplier, 2.0, "blocks are worth more")
	check_eq(GameSession.economy.get_money(), money, "the compactor keeps its blocks (Avery: no selling on its own)")
	check_near(conveyor.stock_litres, conveyor.config.block_litres, 0.01, "one block waiting")
	var inventory: InventoryService = GameSession.inventory
	conveyor.request_take_blocks()
	check(inventory.get_litres(Net.local_peer_id()) > 0.0, "E on the compactor puts blocks in your pack")
	var rate: float = inventory.get_best_rate(Net.local_peer_id())
	check(rate < conveyor.config.block_value_multiplier * 0.99, "blocks tell Bearville their real ice layer, not the price bonus (%.2f)" % rate)


func test_a_belt_can_run_over_the_boardwalk_to_the_bear_shop() -> void:
	_unlock_all()
	var pit: PitConfig = GameSession.pit.config
	var angle: float = deg_to_rad(pit.walkway_degrees)
	var dir: Vector3 = Vector3(cos(angle), 0.0, sin(angle))
	var rim: float = PitOutline.radius_at(pit, angle)
	var deck_y: float = pit.deck_height
	var at: Vector3 = Vector3(dir.x, 0.0, dir.z) * (rim + 3.0)
	hopper.request_place(at, 0.0)
	check(hopper.placed, "hopper at the end of the boardwalk")
	var shop: Vector3 = conveyor.store_pos
	check(shop != Vector3.INF, "the conveyor knows where the shop is")
	var points: Array[Vector3] = [at - dir * 1.0]
	var walk_to: float = pit.camp_size.x * 0.5 - 0.5
	var d: float = rim + 2.0
	while d > walk_to:
		d = maxf(d - 8.0, walk_to)
		points.append(dir * d + Vector3.UP * deck_y)
	points.append(Vector3(shop.x, deck_y, shop.z))
	for k: int in range(1, points.size()):
		conveyor.request_place_belt(points[k - 1], points[k])
	check_eq(conveyor.belts.size(), points.size() - 1, "belts laid over the boardwalk and deck")
	var to_store: bool = conveyor.line["to_store"]
	check(conveyor.is_connected_to(hopper) and to_store, "the line runs to the shop")
	var money: int = GameSession.economy.get_money()
	hopper.host_add(100.0, 100.0)
	for step: int in 400:
		hopper._process(0.1)
		conveyor._process(0.1)
	check(GameSession.economy.get_money() > money, "the shop bought the ice that rode in")


func test_automation_is_saved() -> void:
	_unlock_all()
	hopper.request_place(_from_centre(4.0), 0.0)
	robots.request_place(_from_centre(-4.0))
	robots.host_dig_now(5)
	conveyor.request_place_belt(_from_centre(5.0), _from_centre(5.0) + Vector3(0.0, 0.0, 3.0))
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
	check_eq(conveyor.belts.size(), 1, "belt back")


func test_line_trace_follows_belts_either_way_round() -> void:
	var belts: Array[Dictionary] = [
		{"a": Vector3(5.0, 0.0, 0.0), "b": Vector3(1.0, 0.0, 0.0)},  # laid backwards
		{"a": Vector3(5.0, 0.0, 0.0), "b": Vector3(5.0, 0.0, 4.0)},
		{"a": Vector3(20.0, 0.0, 0.0), "b": Vector3(25.0, 0.0, 0.0)},  # not in the line
	]
	var line: Dictionary = AutomationLine.trace(Vector3.ZERO, belts, Vector3(5.0, 0.0, 5.0), true, 0.3)
	check(_d(line, "connected") > 0.5, "connected")
	check_eq((line["belts"] as Array).size(), 2, "two belts in the line")
	check_near(_d(line, "length"), 1.0 + 4.0 + 4.0 + 1.0, 0.01, "length")
	var open: Dictionary = AutomationLine.trace(Vector3.ZERO, belts, Vector3(5.0, 0.0, 5.0), false, 0.3)
	check(_d(open, "connected") < 0.5, "not connected without a compactor")
