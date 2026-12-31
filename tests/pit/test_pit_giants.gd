extends TestCase
## The giant finds: life-size, in a chamber that just fits them, and old saves
## with the finds they replaced still work.

const CONFIG: PitConfig = preload("res://data/pit/pit_config.tres")
## The tallest and longest a giant may be, so it fits the museum's hall (m).
const MAX_SIZE: Vector3 = Vector3(5.5, 8.1, 15.1)


func test_giants_are_life_size_and_fit_the_chamber() -> void:
	check_eq(CONFIG.final_finds.size(), 5, "one giant for each environment")
	for def: SpecimenDefinition in CONFIG.final_finds:
		check(def.is_final, "%s is a final find" % def.id)
		var model: Node3D = FindModels.display_model(def, 0.0)
		var bounds: AABB = FindModels.visual_bounds(model)
		model.free()
		check(bounds.size.x <= MAX_SIZE.x and bounds.size.y <= MAX_SIZE.y and bounds.size.z <= MAX_SIZE.z,
			"%s: %s fits the museum" % [def.id, bounds.size])
		check(maxf(bounds.size.y, bounds.size.z) >= 7.5, "%s is really big" % def.id)
		var room: Vector3 = PitChamber.room(CONFIG, def)
		check(bounds.size.y + 2.0 < room.y, "%s: room above it" % def.id)
		check(Vector2(bounds.size.x, bounds.size.z).length() * 0.5 + 2.0 < room.z, "%s: room to walk around it" % def.id)
		check(room.z < room.x * 0.6, "%s: a small floor under a wide opening" % def.id)


func test_the_chamber_side_leads_down_to_the_giant() -> void:
	# Drop in at the edge and you walk or slide down to the floor, where the rope is
	# (60 degrees at most; under 45 you can stand on it).
	for index: int in CONFIG.sizes.size():
		CONFIG.use_size(index)
		for def: SpecimenDefinition in CONFIG.final_finds:
			var room: Vector3 = PitChamber.room(CONFIG, def)
			check(room.y < (room.x - room.z) * tan(deg_to_rad(60.0)), "size %d, %s: gentle slope" % [index, def.id])
	CONFIG.use_size(CONFIG.default_size)


func test_old_saves_get_the_new_giant() -> void:
	var tug: SpecimenDefinition = PitLayout.final_find(CONFIG, 1, &"ocean_liner")
	check_eq(tug.id, &"steam_tugboat", "a pit with the ocean liner now has the tugboat")
	var collection: CollectionService = CollectionService.new()
	collection.config = load("res://data/collection/collection_config.tres") as CollectionConfig
	tree.root.add_child(collection)
	collection.load_snapshot({"records": {"ocean_liner": {"times": 1, "best_condition": 100.0}}})
	check(collection.has_found(&"steam_tugboat"), "a claimed ocean liner counts as the tugboat")
	check_eq(collection.giant_progress(), Vector2i(1, 5), "one of five giants")
	collection.queue_free()
	await wait_frames(1)
