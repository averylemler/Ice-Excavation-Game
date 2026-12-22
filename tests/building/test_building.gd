extends TestCase
## Building around camp (Avery, 2026-12-20): lampposts keep machines working
## at night, hole covers rest over holes and flip open, bridges span from the
## deck to the rim, decor stands where you look, and it is all saved.
## See DECISIONS "Building and Decor".

const SEED: int = 4242

var level: Node3D = null
var terrain: PitTerrain = null
var building: BuildingService = null


func before_each() -> void:
	level = (load("res://levels/pit_site.tscn") as PackedScene).instantiate() as Node3D
	tree.root.add_child(level)
	await wait_frames(3)
	GameSession.pit.host_start_pit(SEED)
	terrain = GameSession.ice.block as PitTerrain
	building = GameSession.building
	await wait_frames(2)


func after_each() -> void:
	SaveService.delete_save()
	level.queue_free()
	await wait_frames(2)


func _night() -> void:
	GameSession.day_night.request_set_time(GameSession.day_night.config.day_seconds + 30.0)


# A spot on the ice inside the rim, well away from the camp deck.
func _ice_spot() -> Vector3:
	var pit: PitConfig = GameSession.pit.config
	var c: Vector2 = PitOutline.centre(pit)
	var spot: Vector2 = c + Vector2(0.0, 1.0) * (PitOutline.radius_at(pit, PI * 0.5) - 4.0)
	return terrain.to_global(Vector3(spot.x, terrain.surface_y(), spot.y))


func test_robots_stop_at_night_without_a_lamp() -> void:
	GameSession.upgrades.host_unlock(&"ice_robot")
	GameSession.robots.host_build(_ice_spot())
	check_eq(GameSession.robots.robots.size(), 1, "a robot stands on the ice")
	check(GameSession.robots.works_now(0), "it digs by day")
	_night()
	check(GameSession.day_night.is_night(), "it is night")
	check(not GameSession.robots.works_now(0), "at night it stops with no light nearby")
	check(GameSession.robots.status_text(0).contains("night"), "its sign says why")
	check(building.host_place_free(&"lamppost", _ice_spot() + Vector3(3.0, 0.0, 0.0), 0.0), "a lamppost goes up 3 m away")
	check(GameSession.robots.works_now(0), "with the lamp nearby it keeps digging")
	building.host_clear()
	check(not GameSession.robots.works_now(0), "lamp gone: stopped again")
	GameSession.upgrades.host_unlock(&"robot_floodlights")
	check(GameSession.robots.works_now(0), "Robot Floodlights: robots dig at night anywhere")


func test_camp_lanterns_light_the_deck_and_bright_bulbs_reach_further() -> void:
	_night()
	check(GameSession.lights.works_at_night(Vector3(1.0, 0.3, 1.0)), "the camp lanterns light the deck")
	check(not GameSession.lights.works_at_night(_ice_spot()), "the far ice is dark")
	building.host_place_free(&"lamppost", _ice_spot() + Vector3(11.0, 0.0, 0.0), 0.0)
	check(not GameSession.lights.works_at_night(_ice_spot()), "a lamp 11 m away is too far")
	GameSession.upgrades.host_unlock(&"bright_bulbs")
	check(GameSession.lights.works_at_night(_ice_spot()), "Bright Bulbs reach 50% further")


func test_only_bought_pieces_can_be_built_up_to_the_limit() -> void:
	var plans: BlueprintService = GameSession.blueprints
	plans.request_place(&"lamppost", _ice_spot(), _ice_spot(), 0.0)
	plans.host_finish_all()
	check_eq(building.pieces.size(), 0, "no lampposts before the upgrade")
	GameSession.upgrades.host_unlock(&"lampposts")
	for i: int in 8:
		var at: Vector3 = _ice_spot() + Vector3(i, 0.0, 0.0)
		plans.request_place(&"lamppost", at, at, 0.0)
	plans.host_finish_all()
	check_eq(building.count(&"lamppost"), 6, "six lampposts at first")
	GameSession.upgrades.host_unlock(&"lamp_crates")
	check_eq(building.limit(&"lamppost"), 12, "Crate of Lamps: twelve")


func test_hole_cover_rests_over_a_hole_and_flips_open() -> void:
	var top: Vector3 = terrain.to_local(_ice_spot())
	check(not building.host_place_free(&"hole_cover", _ice_spot(), 0.0), "no cover on flat ice")
	var hole: CarveOp = CarveOp.create(Vector3(top.x, top.y - 0.9, top.z), 1.0, 0.0, 0, 0.0, 0.0)
	hole.tier = CarveOp.ROBOT_TIER
	GameSession.ice.host_machine_carve(hole)
	check(building.host_place_free(&"hole_cover", terrain.to_global(Vector3(top.x, top.y - 1.5, top.z)), 0.3), "a cover over the hole")
	var pos: Vector3 = building.pieces[0]["pos"]
	check_near(terrain.to_local(pos).y, top.y, 0.3, "it rests at the top of the hole")
	await wait_frames(2)
	await tree.physics_frame
	var from: Vector3 = pos + Vector3.UP * 1.0
	var hit: Dictionary = _ray(from, pos + Vector3.DOWN * 0.5, PhysicsLayers.WORLD)
	check(not hit.is_empty(), "shut, you can stand on it")
	building.request_toggle(0)
	var open: bool = building.pieces[0]["open"]
	check(open, "E flips it open")
	await wait_frames(2)
	await tree.physics_frame
	check(_ray(from, pos + Vector3.DOWN * 0.5, PhysicsLayers.WORLD).is_empty(), "open, you can climb down through it")


func test_bridge_spans_from_the_deck_to_the_rim() -> void:
	var pit: PitConfig = GameSession.pit.config
	check(not building.host_place_free(&"bridge", _ice_spot(), 0.0), "a bridge must start on the deck")
	check(building.host_place_free(&"bridge", Vector3(2.0, pit.deck_height, 0.0), PI * 0.5), "a bridge facing +x")
	var start: Vector3 = building.pieces[0]["pos"]
	var length: float = building.pieces[0]["length"]
	check_near(start.x, pit.camp_size.x * 0.5, 0.01, "it starts at the deck's edge")
	var end: Vector3 = start + Vector3(length, 0.0, 0.0)
	check(PitOutline.distance(pit, end.x + pit.camp_center.x, end.z + pit.camp_center.y) > 0.0, "it ends past the rim")
	await wait_frames(2)
	await tree.physics_frame
	var mid: Vector3 = start + Vector3(length * 0.5, 0.0, 0.0)
	check(not _ray(mid + Vector3.UP, mid + Vector3.DOWN, PhysicsLayers.WORLD).is_empty(), "you can walk across it")
	check_eq(BuildingRules.bridge_boxes(start, PI * 0.5, length, 1.6).size(), ceili(length), "one walk box per metre for the bears")


func test_pieces_are_saved_and_covers_go_with_the_pit() -> void:
	building.host_place_free(&"snowman", Vector3(2.0, 0.3, 2.0), 0.0)
	building.host_place_free(&"bridge", Vector3(2.0, 0.3, 0.0), PI * 0.5)
	var saved: Dictionary = building.get_snapshot()
	building.host_clear()
	building.load_snapshot(saved)
	check_eq(building.pieces.size(), 2, "both came back from the save")
	building.reset_for_new_pit()
	check_eq(building.pieces.size(), 1, "a new pit keeps the snowman on the deck but not the bridge")


func _ray(from: Vector3, to: Vector3, mask: int) -> Dictionary:
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from, to, mask)
	return level.get_world_3d().direct_space_state.intersect_ray(query)
