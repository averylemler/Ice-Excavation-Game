extends TestCase
## The machines along a conveyor line (Avery): the Belt Splitter shares ice
## between two belts, the Storage Silo holds it while the line is full, the
## Sorter sends each layer down its own belt, the Ice Polisher makes clear ice
## from deep blocks only, and the bear artist carves clear ice into sculptures
## to sell or put up in Bearville. See DECISIONS "Line machines and the bear artist".

var level: Node3D = null
var hopper: HopperService = null
var conveyor: ConveyorService = null
var machines: LineMachineService = null
var terrain: PitTerrain = null


func before_each() -> void:
	SaveService.save_dir = "user://test_saves"
	SaveService.delete_save()
	level = (load("res://levels/pit_site.tscn") as PackedScene).instantiate() as Node3D
	tree.root.add_child(level)
	await wait_frames(3)
	GameSession.pit.host_start_pit(4242)
	hopper = GameSession.hopper
	conveyor = GameSession.conveyor
	machines = GameSession.line_machines
	terrain = level.find_children("*", "PitTerrain", true, false)[0] as PitTerrain
	await wait_for_loading_screen(level)


func after_each() -> void:
	AutomationWork.set_rule(Callable())
	SaveService.delete_save()
	level.queue_free()
	await wait_frames(2)


# World point beside the pit: `out` m past the rim, `side` m along it.
func _at(out: float, side: float = 0.0) -> Vector3:
	var pit: PitConfig = GameSession.pit.config
	var c: Vector2 = PitOutline.centre(pit)
	return terrain.to_global(Vector3(c.x - PitOutline.radius_at(pit, PI) - out, terrain.surface_y(), c.y + side))


func _belt(from: Vector3, to: Vector3) -> void:
	conveyor.host_build_belt(AutomationLine.port(from, to, 1.0), AutomationLine.port(to, from, 1.0))


func _run(seconds: float) -> void:
	for step: int in int(seconds / 0.1):
		hopper._process(0.1)
		conveyor._process(0.1)
		machines._process(0.1)


func _value(layer: int) -> float:
	return GameSession.pit.config.layers[layer].value_multiplier


func _connected(source: String) -> String:
	var line: Dictionary = conveyor.line_from(source)
	return line["sink"] if line["connected"] else ""


func _num(m: Dictionary, key: String) -> float:
	var value: float = m[key]
	return value


func test_splitter_and_silo() -> void:
	AutomationWork.set_rule(Callable())
	var h: Vector3 = _at(4.0)
	var s: Vector3 = _at(10.0)
	hopper.host_build(h, 0.0)
	machines.host_build(LineMachineList.SPLITTER, s, 0.0)
	conveyor.host_build_compactor(_at(14.0, 5.0), 0.0)
	conveyor.host_build_compactor(_at(14.0, -5.0), 0.0)
	_belt(s, _at(14.0, 5.0))  # one belt out before the belt in
	_belt(h, s)
	_belt(s, _at(14.0, -5.0))
	check_eq(_connected("h:1"), "s:1", "the hopper feeds the splitter")
	check_eq([_connected("s:1/0"), _connected("s:1/1")], ["c:1", "c:2"], "a belt to each compactor")
	hopper.host_add(800.0, 800.0)
	_run(60.0)
	check_near(conveyor.blocks_litres(0), 400.0, 0.1, "half of the ice became blocks in one compactor")
	check_near(conveyor.blocks_litres(1), 400.0, 0.1, "half in the other")
	# One side full: everything goes to the other.
	conveyor.compactors[0]["stock"] = conveyor.config.compactor_stock_litres
	hopper.host_add(400.0, 400.0)
	_run(60.0)
	check_near(conveyor.blocks_litres(1), 800.0, 0.1, "a full compactor's share goes to the other one")
	conveyor.compactors[1]["stock"] = conveyor.config.compactor_stock_litres
	hopper.host_add(1500.0, 1500.0)
	_run(60.0)
	check(machines.machine(1)["stuck"] as bool, "both full: the splitter waits")
	check(_num(machines.machine(1), "litres") <= machines.config.pass_litres + 0.1, "and holds no more than it has room for")
	check(hopper.litres > 700.0, "so the hopper keeps the rest")
	conveyor.request_remove_belt(1)
	check_eq([_connected("s:1/0"), _connected("s:1/1")], ["c:1", "c:2"], "the belts out keep their place")

	# A second line: hopper -> silo -> compactor.
	var h2: Vector3 = _at(4.0, 14.0)
	var b: Vector3 = _at(9.0, 14.0)
	var c3: Vector3 = _at(14.0, 14.0)
	hopper.host_build(h2, 0.0)
	machines.host_build(LineMachineList.SILO, b, 0.0)
	conveyor.host_build_compactor(c3, 0.0)
	_belt(h2, b)
	_belt(b, c3)
	check_eq([_connected("h:2"), _connected("b:2/0")], ["b:2", "c:3"], "the silo stands along the line")
	conveyor.compactors[2]["stock"] = conveyor.config.compactor_stock_litres
	hopper.host_add(1000.0, 1000.0, h2)
	_run(70.0)
	check_near(_num(machines.machine(2), "litres"), 1000.0, 0.1, "the silo holds what the full compactor can't take")
	check_near(_num(hopper.hoppers[1], "litres"), 0.0, 0.1, "the hopper is empty again")
	conveyor.compactors[2]["stock"] = 0.0
	_run(80.0)
	check_near(_num(machines.machine(2), "litres"), 0.0, 0.1, "and feeds it out once there is room")
	check_near(conveyor.blocks_litres(2), 1000.0, 0.1, "all of it pressed")
	AutomationWork.set_rule(func(_spot: Vector3) -> bool: return false)
	machines.host_arrive("b:2", IceLoad.loose(100.0, 100.0))
	_run(5.0)
	check_near(_num(machines.machine(2), "litres"), 100.0, 0.1, "dark at night: the silo sends nothing")


func test_sorter_polisher_and_clear_ice() -> void:
	var h: Vector3 = _at(4.0)
	var r: Vector3 = _at(9.0)
	hopper.host_build(h, 0.0)
	machines.host_build(LineMachineList.SORTER, r, 0.0)
	for side: float in [-6.0, 6.0]:
		conveyor.host_build_compactor(_at(9.0, side), 0.0)
		machines.host_build(LineMachineList.POLISHER, _at(14.0, side), 0.0)
	_belt(h, r)
	_belt(r, _at(9.0, -6.0))
	_belt(r, _at(9.0, 6.0))
	_belt(_at(9.0, -6.0), _at(14.0, -6.0))
	_belt(_at(9.0, 6.0), _at(14.0, 6.0))
	check_eq([_connected("r:1/0"), _connected("r:1/1"), _connected("c:1"), _connected("c:2")], ["c:1", "c:2", "p:2", "p:3"], "the whole factory joins up")
	hopper.host_add(400.0, 400.0 * _value(0))
	hopper.host_add(400.0, 400.0 * _value(6))
	_run(120.0)
	var top: Dictionary = machines.machine(2)
	var deep: Dictionary = machines.machine(3)
	check_eq([_num(top, "ready"), _num(top, "clear")], [400.0, 0.0], "top layer blocks are polished but never clear")
	check_eq([_num(deep, "ready"), _num(deep, "clear")], [400.0, 400.0], "deep blocks turn clear")
	var batch: Dictionary = machines.host_take(3, 200.0)
	var config: AutomationConfig = machines.config
	check_near(_num(batch, "value"), 200.0 * _value(6) * config.block_value_multiplier * config.polish_value_multiplier, 1.0, "polished blocks are worth more")
	check_near(IceLoad.rate(batch), _value(6), 0.01, "Bearville still sees the layer it came from")
	machines.request_route(1, 6, 0)
	check_eq((machines.machine(1)["routes"] as PackedInt32Array)[6], 0, "the player picks each layer's belt")
	hopper.host_add(200.0, 200.0 * _value(6))
	_run(80.0)
	check_eq(_num(machines.machine(2), "clear"), 200.0, "deep ice now rides the first belt")

	# A block with even a little top ice in it does not turn clear.
	var press: BlockPress = BlockPress.new()
	press.press(1, IceLoad.make(IceLoad.Form.LOOSE, 6, 190.0, 0.0, 190.0 * _value(6)), 200.0, 1.5)
	press.press(1, IceLoad.make(IceLoad.Form.LOOSE, 0, 40.0, 0.0, 40.0), 200.0, 1.5)
	check_eq(press.stock(1).batches[0]["layer"], 0, "a mixed block counts as its shallowest ice")

	# Everything is saved.
	var sections: Dictionary = SaveService.build_save_data()["sections"]
	machines.reset_for_new_pit()
	check_eq(machines.machines.size(), 0, "a new pit has none")
	machines.load_snapshot(sections["line_machines"] as Dictionary)
	check_eq(machines.machines.size(), 3, "machines back")
	check_eq(_connected("r:1/1"), "c:2", "and joined to their belts")
	check_eq(machines.host_take_clear(2, 200.0).get("layer", -1), 6, "with their ice")


func test_artist_needs_the_upgrade_and_carves_clear_ice() -> void:
	var workers: WorkerService = GameSession.workers
	var artist: WorkerArtist = workers.artist
	(level.get_node("%CheatConsole") as CheatConsole).execute("bear_hire")
	workers.request_assign(0, WorkerService.Role.ARTIST)
	check_eq(workers.count_role(WorkerService.Role.ARTIST), 0, "no artist before buying it in the shop")
	var upgrades: UpgradeService = GameSession.upgrades
	upgrades.host_unlock(&"ice_polisher")
	GameSession.economy.host_add_money(1000000, &"test")
	upgrades.request_buy(&"bear_artist")
	check(not upgrades.is_owned(&"bear_artist"), "the artist waits for 33 m")
	GameSession.milestones.host_reach(33.5)
	upgrades.request_buy(&"bear_artist")
	check(upgrades.is_owned(&"bear_artist"), "sold in the shop from 33 m")
	workers.request_assign(0, WorkerService.Role.ARTIST)
	check_eq(workers.count_role(WorkerService.Role.ARTIST), 1, "a bear can be the artist now")

	machines.host_build(LineMachineList.POLISHER, _at(9.0), 0.0)
	machines.host_arrive("p:1", IceLoad.make(IceLoad.Form.BLOCK, 1, 200.0, 600.0, 400.0))
	_run(8.0)
	artist._process(0.1)
	check(artist.carving.is_empty(), "polished top ice is no use to the artist")
	for k: int in 3:
		machines.host_arrive("p:1", IceLoad.make(IceLoad.Form.BLOCK, 4, 200.0, 3600.0, 2400.0))
	_run(20.0)
	artist._process(0.1)
	check_eq(artist.carving.get("layer", -1), 4, "it carves clear ice")
	check_near(machines.waiting(1), 200.0, 0.1, "the other clear ice is kept for it; only the polished block can go")
	artist._process(workers.config.sculpt_seconds)
	artist._process(0.1)
	artist._process(workers.config.sculpt_seconds)
	check_eq(artist.waiting().size(), 2, "two sculptures finished")
	var money: int = GameSession.economy.get_money()
	var price: int = artist.price_of(0)
	check(price > int(3600.0 * GameSession.economy.get_price_per_litre() * 1.5 * 2.0), "worth far more than the clear ice")
	artist.request_sell(0)
	check_eq(GameSession.economy.get_money(), money + price, "sold for its price")
	artist.request_put_up(1)
	check_eq([artist.waiting().size(), artist.in_town()], [0, 1], "the other stands in Bearville")
	var automation: PitSiteAutomation = level.get_node("Automation") as PitSiteAutomation
	var spot: Vector3 = automation.sculpture_view.body(1).global_position
	var centre: Vector3 = VillageLayout.new(GameSession.village.config, GameSession.pit.config).centre()
	check(spot.distance_to(centre) < 12.0, "on the street")
	var saved: Dictionary = workers.get_snapshot()
	workers.reset_for_new_pit()
	check_eq(artist.in_town(), 1, "it stays for the next pit")
	artist.load_snapshot({})
	workers.load_snapshot(saved)
	check_eq(artist.in_town(), 1, "and is saved")


func test_blueprints_boxes_and_haulers() -> void:
	var blueprints: BlueprintService = GameSession.blueprints
	for kind: StringName in AutomationKinds.LINE_KINDS:
		check(blueprints.kind_refusal(kind) != "", "%s is locked before buying it" % kind)
	(level.get_node("%CheatConsole") as CheatConsole).execute("give_line_machines")
	GameSession.economy.host_add_money(100000, &"test")
	var i: int = 0
	for kind: StringName in AutomationKinds.LINE_KINDS:
		blueprints.request_place(kind, _at(9.0, i * 4.0), _at(9.0, i * 4.0), 0.0)
		i += 1
	check_eq(blueprints.blueprints.size(), 4, "a paid blueprint of each")
	check(blueprints.refusal(&"silo", _at(9.0, 1.0), _at(9.0, 1.0)) != "", "not on top of another machine")
	blueprints.host_finish_all()
	check_eq(machines.machines.size(), 4, "all four built")
	await wait_frames(2)
	var automation: PitSiteAutomation = level.get_node("Automation") as PitSiteAutomation
	automation.line_machine_view.machine_body(2).interact()
	check(automation.sorter_box.is_open() and automation.menu_open(), "E on a sorter opens its box")
	automation.sorter_box._pick(0, 2)
	check_eq((machines.machine(2)["routes"] as PackedInt32Array)[0], 2, "the box sets a route")
	automation.sorter_box.close()
	check(automation.workers.artist.host_give(), "a sculpture beside the polisher")
	await wait_frames(1)
	(automation.sculpture_view.body(0) as Interactable).interact()
	check(automation.sculpture_box.is_open(), "E on a sculpture opens its box")
	automation.sculpture_box.close()
	# A hauler empties a silo no belt leaves.
	var silo: int = machines.machines[2]["id"]
	machines.host_arrive(machines.machine(silo)["key"] as String, IceLoad.loose(60.0, 60.0 * _value(2)))
	(level.get_node("%CheatConsole") as CheatConsole).execute("bear_hire")
	var workers: WorkerService = GameSession.workers
	workers.request_assign(0, WorkerService.Role.HAULER)
	var money: int = GameSession.economy.get_money()
	for step: int in 600:
		workers.haulers._process(0.25)
	check_near(_num(machines.machine(silo), "litres"), 0.0, 0.1, "the hauler fetched the silo's ice")
	check(GameSession.economy.get_money() > money, "and sold it")
