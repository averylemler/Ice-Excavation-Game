extends TestCase
## Blueprints (Avery): paying to place one ($500 for the first machine of a
## kind, $1,000 more for each next one, belts $50 a metre), filling it with
## ice from the pack until it is built, cancelling it for the money and ice
## back, saving it, and the outline filling in from the bottom up.

var level: Node3D = null
var blueprints: BlueprintService = null
var hopper: HopperService = null
var conveyor: ConveyorService = null
var terrain: PitTerrain = null
var view: BlueprintView = null


func before_each() -> void:
	SaveService.save_dir = "user://test_saves"
	SaveService.delete_save()
	level = (load("res://levels/pit_site.tscn") as PackedScene).instantiate() as Node3D
	tree.root.add_child(level)
	await wait_frames(3)
	GameSession.pit.host_start_pit(4242)
	blueprints = GameSession.blueprints
	hopper = GameSession.hopper
	conveyor = GameSession.conveyor
	terrain = level.find_children("*", "PitTerrain", true, false)[0] as PitTerrain
	await wait_for_loading_screen(level)
	view = level.find_children("*", "BlueprintView", true, false)[0] as BlueprintView
	for id: StringName in [&"ice_robot", &"ice_hopper", &"conveyor_line", &"trading_chute", &"bigger_pack_1", &"bigger_pack_2"]:
		GameSession.upgrades.host_unlock(id)


func after_each() -> void:
	SaveService.delete_save()
	level.queue_free()
	await wait_frames(2)


# World point on the surface `out` metres outside the rim at `angle`.
func _yard(out: float, angle: float = PI) -> Vector3:
	var pit: PitConfig = GameSession.pit.config
	var c: Vector2 = PitOutline.centre(pit)
	var r: float = PitOutline.radius_at(pit, angle) + out
	return terrain.to_global(Vector3(c.x + cos(angle) * r, terrain.surface_y(), c.y + sin(angle) * r))


func _money() -> int:
	return GameSession.economy.get_money()


func _last_id() -> int:
	var id: int = blueprints.blueprints[blueprints.blueprints.size() - 1]["id"]
	return id


func test_machine_prices_start_at_500_and_rise_by_1000() -> void:
	GameSession.economy.host_add_money(20000, &"test")
	check_eq(blueprints.price_of(&"hopper"), 500, "the first hopper costs $500")
	var before: int = _money()
	blueprints.request_place(&"hopper", _yard(4.0), _yard(4.0), 0.0)
	check_eq(blueprints.blueprints.size(), 1, "blueprint placed")
	check_eq(before - _money(), 500, "paid on placing (Avery)")
	check_eq(blueprints.price_of(&"hopper"), 1500, "the next one costs $1,000 more")
	blueprints.request_place(&"hopper", _yard(4.0, PI + 0.3), _yard(4.0, PI + 0.3), 0.0)
	check_eq(blueprints.price_of(&"hopper"), 2500, "and the next")
	check_eq(blueprints.price_of(&"compactor"), 500, "each kind counts on its own")
	var a: Vector3 = _yard(6.0, PI + 0.6)
	var b: Vector3 = a + Vector3(0.0, 0.0, 4.0)
	check_eq(blueprints.price_of(&"belt", a, b), 200, "belts are $50 a metre")


func test_not_enough_money_or_a_bad_spot_places_nothing() -> void:
	blueprints.request_place(&"hopper", _yard(4.0), _yard(4.0), 0.0)
	check_eq(blueprints.blueprints.size(), 0, "no money, no blueprint")
	GameSession.economy.host_add_money(5000, &"test")
	blueprints.request_place(&"hopper", _yard(-3.0), _yard(-3.0), 0.0)
	check_eq(blueprints.blueprints.size(), 0, "not inside the pit")
	blueprints.request_place(&"hopper", _yard(4.0), _yard(4.0), 0.0)
	blueprints.request_place(&"compactor", _yard(4.0) + Vector3(0.5, 0.0, 0.0), _yard(4.0), 0.0)
	check_eq(blueprints.blueprints.size(), 1, "not on top of another machine")


func test_filling_with_ice_builds_it_and_it_fills_in_from_the_bottom() -> void:
	GameSession.economy.host_add_money(5000, &"test")
	blueprints.request_place(&"hopper", _yard(4.0), _yard(4.0), 0.0)
	var id: int = _last_id()
	var need: float = blueprints.blueprints[0]["need"]
	var peer: int = Net.local_peer_id()
	var inventory: InventoryService = GameSession.inventory
	inventory.host_add_ice(peer, need * 0.5)
	blueprints.request_fill(id)
	check_near(inventory.get_litres(peer), 0.0, 0.01, "the pack poured in")
	var have: float = blueprints.blueprints[0]["have"]
	check_near(have, need * 0.5, 0.01, "half full")
	check(hopper.hoppers.is_empty(), "not built yet")
	for i: int in 120:
		view._process(1.0 / 60.0)
	check_near(view.shown_share(id), 0.5, 0.01, "the outline filled in half way")
	inventory.host_add_ice(peer, need)
	blueprints.request_fill(id)
	check_eq(hopper.hoppers.size(), 1, "full: the hopper is built")
	check(blueprints.blueprints.is_empty(), "the blueprint is gone")
	check_near(inventory.get_litres(peer), need * 0.5, 0.01, "only what it needed left the pack")


func test_cancel_gives_the_money_and_ice_back() -> void:
	GameSession.economy.host_add_money(5000, &"test")
	var start: int = _money()
	blueprints.request_place(&"compactor", _yard(4.0), _yard(4.0), 0.0)
	var peer: int = Net.local_peer_id()
	GameSession.inventory.host_add_ice(peer, 50.0)
	blueprints.request_fill(_last_id())
	blueprints.request_cancel(_last_id())
	check(blueprints.blueprints.is_empty(), "cancelled")
	check_eq(_money(), start, "money back")
	check_near(GameSession.inventory.get_litres(peer), 50.0, 0.01, "ice back")


func test_blueprints_are_saved() -> void:
	GameSession.economy.host_add_money(5000, &"test")
	var at: Vector3 = _yard(4.0)
	blueprints.request_place(&"chute", at, at, 1.0)
	GameSession.inventory.host_add_ice(Net.local_peer_id(), 30.0)
	blueprints.request_fill(_last_id())
	var sections: Dictionary = SaveService.build_save_data()["sections"]
	check(sections.has("blueprints"), "saved section")
	blueprints.reset_for_new_pit()
	check(blueprints.blueprints.is_empty(), "cleared")
	blueprints.load_snapshot(sections["blueprints"] as Dictionary)
	check_eq(blueprints.blueprints.size(), 1, "blueprint back")
	var bp: Dictionary = blueprints.blueprints[0]
	check_eq([bp["kind"], bp["a"], bp["yaw"]], [&"chute", at, 1.0], "where it was, facing the same way")
	check_near(bp["have"] as float, 30.0, 0.01, "with the ice already in it")


func test_locked_kinds_cannot_be_placed() -> void:
	GameSession.upgrades.load_snapshot({})
	GameSession.economy.host_add_money(5000, &"test")
	check(blueprints.kind_refusal(&"chute") != "", "the Trading Chute needs its upgrade")
	blueprints.request_place(&"chute", _yard(4.0), _yard(4.0), 0.0)
	check(blueprints.blueprints.is_empty(), "nothing placed")
