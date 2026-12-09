extends TestCase
## The find collection and the walk-in museum: a freed find leaves the ice,
## flies to its stand, its label shows when and how well it was found, and
## the collection is saved.

var level: Node3D = null
var museum: Museum = null
var collection: CollectionService = null
var console: CheatConsole = null


func before_each() -> void:
	SaveService.save_dir = "user://test_saves"
	SaveService.delete_save()
	level = (load("res://levels/pit_site.tscn") as PackedScene).instantiate() as Node3D
	tree.root.add_child(level)
	await wait_frames(3)
	GameSession.pit.host_start_pit(4242)
	(GameSession.ice.block as PitTerrain).rebuild_all_now()
	await wait_frames(2)
	museum = level.get_node("Museum") as Museum
	collection = level.get_node("%CollectionService") as CollectionService
	console = level.get_node("%CheatConsole") as CheatConsole


func after_each() -> void:
	SaveService.delete_save()
	level.queue_free()
	await wait_frames(2)


func test_museum_has_a_stand_for_every_find() -> void:
	check(collection.all_definitions().size() >= 12, "every kind of find is listed")
	check_eq(museum.shown_count(), 0, "nothing on show yet")
	console.execute("collect_all")
	check_eq(museum.shown_count(), collection.all_definitions().size(), "every stand shows its find")
	console.execute("collection_clear")
	check_eq(museum.shown_count(), 0, "museum emptied")


func test_freed_find_flies_to_the_board() -> void:
	console.execute("pit_goto_find 1")
	var find: Specimen = GameSession.specimen.finds[0]
	console.execute("specimen_reveal 98")
	for i: int in 30:
		if GameSession.specimen.is_freed(0):
			break
		await wait_frames(1)
	check(GameSession.specimen.is_freed(0), "the mound's find is freed")
	check(collection.has_found(find.definition.id), "recorded in the collection")
	check(not find.visible, "the find left the ice")
	check_eq(museum.shown_count(), 0, "not on its stand until it lands")
	var config: MuseumConfig = museum.config
	await tree.create_timer(config.rise_seconds + config.fly_seconds + 0.3).timeout
	check_eq(museum.shown_count(), 1, "landed on its stand")
	var record: Dictionary = collection.record_of(find.definition.id)
	var first_found: int = record.get("first_found", 0)
	var on_expedition: int = record.get("expedition", 0)
	check(first_found > 0, "the first-found time is recorded")
	check_eq(on_expedition, 1, "on expedition 1")
	var label: String = MuseumExhibit.label_text(find.definition, record)
	check(label.contains(find.definition.display_name) and label.contains("Expedition 1") and label.contains("Quality"),
			"the label names it, the expedition and its quality: %s" % label)
	SaveService.save_now()
	collection.load_snapshot({})
	check(not collection.has_found(find.definition.id), "forgotten")
	check(SaveService.load_into_session(), "save loads")
	check(collection.has_found(find.definition.id), "the collection comes back from the save")
	check(not GameSession.specimen.finds[0].visible, "a freed find stays out of the ice after loading")
