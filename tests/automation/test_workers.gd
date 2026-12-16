extends TestCase
## Bear workers and depth milestones: hiring needs 3 igloos in Bearville and money and
## doubles in price, wages are paid each day, diggers bore the nearest
## sector, haulers empty robot bins, operators raise block prices, and
## upgrades with a min_depth wait for the milestone. See DECISIONS "Bear workers".

var level: Node3D = null
var workers: WorkerService = null
var milestones: MilestoneService = null


func before_each() -> void:
	SaveService.save_dir = "user://test_saves"
	SaveService.delete_save()
	level = (load("res://levels/pit_site.tscn") as PackedScene).instantiate() as Node3D
	tree.root.add_child(level)
	await wait_frames(3)
	GameSession.pit.host_start_pit(4242)
	workers = GameSession.workers
	milestones = GameSession.milestones
	await wait_for_loading_screen(level)


func after_each() -> void:
	SaveService.delete_save()
	level.queue_free()
	await wait_frames(2)


func _role(index: int) -> int:
	var role: int = workers.bears[index]["role"]
	return role


## Builds Bearville until it has the igloos bears need (host cheat path).
func _build_igloos() -> void:
	var village: VillageService = GameSession.village
	while not workers.hire_unlocked() and not village.waits_for_deeper_ice() and not village.is_complete():
		village.host_add_sale(village.needed(), 1)  # Firn ice: Snowpack only builds 2


func test_hiring_needs_igloos_and_money_and_doubles() -> void:
	GameSession.economy.host_add_money(10000, &"test")
	workers.request_hire()
	check_eq(workers.bears.size(), 0, "no bears before Bearville has igloos")
	milestones.host_reach(8.0)
	workers.request_hire()
	check_eq(workers.bears.size(), 0, "digging deep is not enough")
	var village: VillageService = GameSession.village
	while workers.igloos_built() < 2 and not village.waits_for_deeper_ice():
		village.host_add_sale(village.needed(), 1)  # Firn ice: Snowpack only builds 2
	workers.request_hire()
	check_eq(workers.bears.size(), 0, "2 igloos are not enough")
	_build_igloos()
	check_eq(workers.igloos_built(), 3, "3 igloos built")
	var money: int = GameSession.economy.get_money()
	workers.request_hire()
	check_eq(workers.bears.size(), 1, "hired")
	check_eq(GameSession.economy.get_money(), money - 500, "first bear $500")
	check_eq(workers.next_cost(), 1000, "next bear doubles")
	workers.request_hire()
	check_eq(GameSession.economy.get_money(), money - 1500, "second bear $1,000")
	check_eq(_role(0), WorkerService.Role.IDLE, "new bears wait at camp")


func test_wages_are_paid_each_day_or_the_bear_stops() -> void:
	_build_igloos()
	GameSession.economy.host_add_money(550, &"test")
	workers.request_hire()
	check_eq(GameSession.economy.get_money(), 50, "money left for one wage")
	workers._apply_pay_day()
	check_eq(GameSession.economy.get_money(), 0, "paid $50")
	var unpaid: bool = workers.bears[0]["unpaid"]
	check(not unpaid, "paid bear works")
	workers._apply_pay_day()
	unpaid = workers.bears[0]["unpaid"]
	check(unpaid, "a bear that can't be paid stops")


func test_digger_bores_the_nearest_sector_and_sells_without_a_hopper() -> void:
	_build_igloos()
	GameSession.economy.host_add_money(500, &"test")
	workers.request_hire()
	workers.request_assign(0, WorkerService.Role.DIGGER)
	check_eq(_role(0), WorkerService.Role.DIGGER, "digger")
	var top: float = workers.bears[0]["dig_y"]
	var money: int = GameSession.economy.get_money()
	for i: int in 8:
		workers._apply_dig(0, 1.0e9)
	var dig_y: float = workers.bears[0]["dig_y"]
	check_near(top - dig_y, 8 * workers.config.dig.bite_depth, 0.01, "dug 8 bites")
	check(GameSession.economy.get_money() > money, "the bear hauled its ice to the store")


func test_hauler_empties_robot_bins_and_operator_raises_block_price() -> void:
	_build_igloos()
	GameSession.upgrades.host_unlock(&"ice_robot")
	var robots: RobotService = GameSession.robots
	var terrain: PitTerrain = GameSession.ice.block as PitTerrain
	var pit: PitConfig = GameSession.pit.config
	var c: Vector2 = PitOutline.centre(pit)
	var r: float = PitOutline.radius_at(pit, PI) - 4.0
	robots.request_place(terrain.to_global(Vector3(c.x - r, terrain.surface_y(), c.y)))
	robots.host_dig_now(6)
	var bin: float = robots.robots[0]["bin"]
	GameSession.economy.host_add_money(1500, &"test")
	workers.request_hire()
	workers.request_hire()
	workers.request_assign(0, WorkerService.Role.HAULER)
	var money: int = GameSession.economy.get_money()
	workers._apply_haul()
	var after: float = robots.robots[0]["bin"]
	check_near(bin - after, minf(bin, workers.config.haul_litres), 0.01, "hauler took ice from the bin")
	check(GameSession.economy.get_money() > money, "and sold it (no hopper)")
	workers.request_assign(1, WorkerService.Role.OPERATOR)
	check_near(GameSession.conveyor.extra_multiplier, workers.config.operator_bonus, 0.001, "operator bonus on the line")


func test_upgrades_wait_for_their_depth_milestone() -> void:
	var upgrades: UpgradeService = GameSession.upgrades
	GameSession.economy.host_add_money(100000, &"test")
	upgrades.request_buy(&"ice_robot")
	upgrades.request_buy(&"ice_hopper")
	upgrades.request_buy(&"conveyor_line")
	check(not upgrades.is_owned(&"conveyor_line"), "conveyors wait for 7 m")
	milestones.host_reach(8.0)
	upgrades.request_buy(&"conveyor_line")
	check(upgrades.is_owned(&"conveyor_line"), "conveyors after 7 m")
	upgrades.request_buy(&"ice_robot_2")
	check(not upgrades.is_owned(&"ice_robot_2"), "second robot waits for 12 m")


func test_digging_deeper_reaches_milestones_and_is_saved() -> void:
	GameSession.upgrades.host_unlock(&"ice_robot")
	var robots: RobotService = GameSession.robots
	var terrain: PitTerrain = GameSession.ice.block as PitTerrain
	var pit: PitConfig = GameSession.pit.config
	var c: Vector2 = PitOutline.centre(pit)
	var r: float = PitOutline.radius_at(pit, PI) - 4.0
	robots.request_place(terrain.to_global(Vector3(c.x - r, terrain.surface_y(), c.y)))
	robots.host_dig_now(25)
	check(milestones.depth_reached() > 3.1, "the robot's bore counts (%.1f m)" % milestones.depth_reached())
	check_eq(milestones.reached, 1, "first milestone")
	var sections: Dictionary = SaveService.build_save_data()["sections"]
	milestones.reset_for_new_pit()
	check_eq(milestones.reached, 0, "reset")
	milestones.load_snapshot(sections["milestones"] as Dictionary)
	check_eq(milestones.reached, 1, "milestone back after loading")
