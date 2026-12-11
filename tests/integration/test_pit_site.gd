extends TestCase
## Plays the open pit through the real level: the pit builds with finds in
## the right layers, chipping fills the pack with layer-priced ice, hard
## layers need better tools, ladders, the bucket lift, the compactor, letters,
## and saving and loading the pit.

const PIT_SAVE: String = "user://test_saves/pit_1.save"
const SEED: int = 4242

var level: Node3D = null
var terrain: PitTerrain = null


func before_each() -> void:
	SaveService.save_dir = "user://test_saves"
	DirAccess.remove_absolute(PIT_SAVE)
	level = (load("res://levels/pit_site.tscn") as PackedScene).instantiate() as Node3D
	tree.root.add_child(level)
	await wait_frames(3)
	GameSession.pit.host_start_pit(SEED)
	terrain = GameSession.ice.block as PitTerrain
	await wait_frames(2)


func after_each() -> void:
	SaveService.delete_save()
	level.queue_free()
	await wait_frames(2)


# Swings a tool straight down at pit-space (x, z) from just above height y.
func _chip(x: float, y: float, z: float, tool: StringName) -> void:
	GameSession.ice._last_swing_msec.clear()
	GameSession.ice.request_carve(terrain.to_global(Vector3(x, y, z)), Vector3.DOWN, tool)


# Digs a shaft with exact carves (ignores hardness), like the pit_shaft cheat.
func _shaft(x: float, z: float, to_y: float) -> void:
	var y: float = terrain.surface_y()
	var seed: int = 5000
	while y > to_y:
		GameSession.ice.host_carve_exact(CarveOp.create(Vector3(x, y, z), 0.5, 0.0, seed, 0.0, 0.0))
		seed += 1
		y -= 0.3


func test_pit_builds_finds_by_layer_and_mounds() -> void:
	var config: PitConfig = GameSession.pit.config
	var expected: int = 0
	var usable: float = PitOutline.area(config) - config.camp_rect().get_area()
	for layer: PitLayer in config.layers:
		expected += PitLayout.find_count(layer, usable)
	expected += GameSession.pit.mounds.size()
	# Each kind is buried once per pit, so with fewer kinds than slots some
	# slots stay empty (PitFindPlan); every planned find is built.
	check_eq(GameSession.specimen.finds.size(), GameSession.pit.layout.size(), "every planned find is built")
	check(GameSession.specimen.finds.size() <= expected, "no more finds than layer slots and mounds")
	check(GameSession.pit.mounds.size() >= 2, "mounds near camp (%d)" % GameSession.pit.mounds.size())
	for i: int in GameSession.pit.layout.size():
		var entry: Dictionary = GameSession.pit.layout[i]
		var layer: int = entry["layer"]
		var mound: int = entry["mound"]
		var def: SpecimenDefinition = entry["definition"]
		var box: AABB = entry["box"]
		if mound >= 0:
			check(config.mound_find_pool.has(def), "%s belongs in a mound" % def.id)
			check(GameSession.pit.mounds[mound].encloses(box), "%s fully inside its mound" % def.id)
			continue
		check(config.layers[layer].find_pool.has(def), "%s belongs in layer %d" % [def.id, layer + 1])
		var bottom: float = config.layer_top(layer) - config.layers[layer].thickness
		check(box.position.y >= bottom and box.end.y <= config.layer_top(layer), "%s fully inside its layer" % def.id)
	check(GameSession.specimen.specimen == null, "nothing focused before digging")
	check(GameSession.specimen.finds[0].get_exposure() < 0.05, "finds start buried")
	var top: Vector3 = GameSession.pit.mounds[0].get_center() + Vector3.UP * GameSession.pit.mounds[0].size.y * 0.4
	check(terrain.sample(top) < 0.0, "a mound is raised ice above the flat surface")


func test_same_seed_same_pit_new_seed_new_pit() -> void:
	var first: Array[Dictionary] = GameSession.pit.layout.duplicate(true)
	GameSession.pit.host_start_pit(SEED)
	check_eq(str(GameSession.pit.layout), str(first), "same seed, same finds in the same places")
	GameSession.pit.host_start_pit(SEED + 1)
	check(str(GameSession.pit.layout) != str(first), "another seed gives another pit")


func test_chip_top_layer_and_sell() -> void:
	_chip(21.0, terrain.surface_y() + 0.01, 23.0, &"toothpick")
	var litres: float = GameSession.inventory.get_litres(1)
	check(litres > 0.01, "toothpick chips the top layer (%.3f L)" % litres)
	check_near(GameSession.inventory.get_value(1), litres, 0.0001, "top layer ice worth x1")
	GameSession.inventory.host_add_ice(1, 10.0, 40.0)
	GameSession.economy.request_sell()
	check(GameSession.economy.get_money() >= floori(40.0 * GameSession.economy.get_price_per_litre()),
		"selling pays for value, not litres ($%d)" % GameSession.economy.get_money())


func test_second_layer_needs_a_better_tool() -> void:
	var y2: float = GameSession.pit.config.layer_top(1) - 0.3
	_shaft(31.0, 24.0, y2 + 0.4)
	var before: int = GameSession.ice.total_carves
	_chip(31.0, y2 + 0.05, 24.0, &"toothpick")
	check_eq(GameSession.ice.total_carves, before + 1, "the swing happened")
	check_near(GameSession.inventory.get_litres(1), 0.0, 0.0001, "but cut nothing in the firn")
	GameSession.upgrades.host_unlock(&"tool_chisel")
	_chip(31.0, y2 + 0.05, 24.0, &"chisel")
	check(GameSession.inventory.get_litres(1) > 0.01, "the chisel cuts it")
	check(GameSession.inventory.get_value(1) > GameSession.inventory.get_litres(1) * 1.5, "firn is worth more")
	check_eq(GameSession.rumors.deepest_layer, 1, "reached layer 2")
	check(GameSession.rumors.delivered.size() >= 2, "welcome letter + layer 2 rumor")


func test_camp_deck_and_round_rim_cannot_be_dug() -> void:
	var post: Vector2 = GameSession.pit.config.post_positions()[0]
	var p: Vector3 = Vector3(post.x, terrain.surface_y() - 1.0, post.y)
	GameSession.ice.host_carve_exact(CarveOp.create(p, 0.4, 0.0, 1, 0.0, 0.0))
	check(terrain.sample(p) < 0.0, "camp post stays")
	# The rim is round (PitOutline) and widens going down: ice just inside it
	# stays, outside is air.
	var config: PitConfig = GameSession.pit.config
	var centre: Vector2 = PitOutline.centre(config)
	var y: float = terrain.surface_y() - 0.5
	var rim: float = PitOutline.radius_at(config, 0.0) * config.rim_scale(y)
	var wall: Vector3 = Vector3(centre.x + rim - 0.03, y, centre.y)
	GameSession.ice.host_carve_exact(CarveOp.create(wall, 0.4, 0.0, 2, 0.0, 0.0))
	check(terrain.sample(wall) < 0.0, "rock wall skin stays")
	check(terrain.sample(wall + Vector3(0.6, 0.0, 0.0)) > 0.0, "no ice outside the rim")
	check(terrain.sample(Vector3(1.0, terrain.surface_y() - 1.0, 1.0)) > 0.0, "the square's corners are not ice")


func test_ladder_lift_and_compactor() -> void:
	var machines: MachineService = GameSession.machines
	machines.request_place_ladder(Vector3(3.0, -3.0, 3.0), 0.0)
	check_eq(machines.ladders.size(), 1, "ladder placed in the pit")
	var height: float = machines.ladders[0]["height"]
	check_near(height, 4.0, 0.01, "reaches 1 m above the surface")
	machines.request_place_ladder(Vector3(3.0, 0.0, 3.0), 0.0)
	check_eq(machines.ladders.size(), 1, "no ladder on the surface")
	machines.request_remove_ladder(0)
	check_eq(machines.ladders.size(), 0, "taken down")
	GameSession.inventory.host_add_ice(1, 30.0, 60.0)
	machines.request_load_bucket()
	check_eq(machines.bucket_phase, MachineService.Phase.BOTTOM, "no lift before buying it")
	GameSession.upgrades.host_unlock(machines.config.lift_upgrade)
	GameSession.upgrades.host_unlock(machines.config.compactor_upgrade)
	GameSession.inventory.host_add_ice(1, 20.0, 20.0)
	machines.request_compact()
	check_near(GameSession.inventory.get_litres(1), 50.0 / GameSession.machines.config.compact_ratio, 0.01,
		"compactor squeezed 50 L of fresh ice")
	check_near(GameSession.inventory.get_value(1), 80.0, 0.01, "worth the same")
	machines.request_compact()
	check_near(GameSession.inventory.get_litres(1), 50.0 / GameSession.machines.config.compact_ratio, 0.01,
		"compacted ice isn't squeezed twice")
	machines.request_load_bucket()
	check_eq(machines.bucket_phase, MachineService.Phase.UP, "bucket goes up")
	check_near(GameSession.inventory.get_litres(1), 0.0, 0.01, "pack emptied into it")
	var money: int = GameSession.economy.get_money()
	await tree.create_timer(machines.trip_seconds() + 0.3).timeout
	check(GameSession.economy.get_money() > money, "lift sold the ice at the top")


func test_save_and_load_pit() -> void:
	_shaft(10.0, 12.0, terrain.surface_y() - 2.0)
	GameSession.machines.request_place_ladder(Vector3(6.0, -2.0, 6.0), 1.0)
	var ice_before: PackedByteArray = terrain.to_bytes()
	var seed: int = GameSession.pit.seed
	check(SaveService.save_now(), "saved")
	check(SaveService.save_path().ends_with("pit_1.save"), "pit has its own save file")
	GameSession.pit.host_start_pit(seed + 7)
	check(SaveService.load_into_session(), "loaded")
	check_eq(GameSession.pit.seed, seed, "same pit")
	check(terrain.to_bytes() == ice_before, "dug ice identical after load")
	check_eq(GameSession.machines.ladders.size(), 1, "ladder restored")
	check(GameSession.rumors.delivered.size() >= 1, "letters restored")


func test_dig_through_the_floor_into_the_chamber_and_claim_the_final_find() -> void:
	# The deep pit: the last ice can be dug through into the chamber below,
	# where the giant final find stands; claiming it pays once.
	var config: PitConfig = GameSession.pit.config
	var final_def: SpecimenDefinition = GameSession.pit.final_find
	check(final_def != null and final_def.is_final, "this pit has a final find")
	var chamber: PitChamber = level.get_node("Chamber") as PitChamber
	check(chamber != null, "the level built the chamber")
	var spot: Vector2 = config.camp_center + Vector2(9.0, 3.0)
	var at: Vector3 = Vector3(spot.x, config.floor_y() + 0.2, spot.y)
	check(terrain.sample(at) < 0.0, "ice right above the chamber")
	check(terrain.sample(Vector3(spot.x, config.floor_y() - 0.1, spot.y)) > 0.0, "air under the ice")
	GameSession.ice.host_carve_exact(CarveOp.create(at, 0.5, 0.0, 77, 0.0, 0.0))
	check(terrain.sample(at) > 0.0, "dug through the floor")
	check(chamber.contains(Vector3(spot.x, config.floor_y() - 2.0, spot.y)), "below the hole is the chamber")
	check(not chamber.contains(Vector3(spot.x, config.floor_y() + 1.0, spot.y)), "the ice is not")
	# The chamber is only drawn from down in the last layer.
	chamber.update_view(Vector3(spot.x, terrain.surface_y(), spot.y))
	check(not chamber.visible, "hidden from the top")
	chamber.update_view(Vector3(spot.x, config.floor_y() - 2.0, spot.y))
	check(chamber.visible, "shown from inside")
	var money: int = GameSession.economy.get_money()
	GameSession.pit.request_claim_final()
	check_eq(GameSession.economy.get_money(), money + final_def.base_bonus, "claiming pays the bonus")
	check(GameSession.pit.final_claimed, "claimed")
	check(GameSession.collection.has_found(final_def.id), "in the collection")
	GameSession.pit.request_claim_final()
	check_eq(GameSession.economy.get_money(), money + final_def.base_bonus, "only once")
	var saved: Dictionary = GameSession.pit.get_snapshot()
	var saved_claim: bool = saved.get("final_claimed", false)
	check(saved_claim, "saved as claimed")
