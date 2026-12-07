extends TestCase
## The find collection and the board at camp: a freed find leaves the ice,
## flies onto the board, and the collection is saved.

var level: Node3D = null
var board: FindBoard = null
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
	board = level.get_node("FindBoard") as FindBoard
	collection = level.get_node("%CollectionService") as CollectionService
	console = level.get_node("%CheatConsole") as CheatConsole


func after_each() -> void:
	SaveService.delete_save()
	level.queue_free()
	await wait_frames(2)


func test_board_has_a_slot_for_every_find() -> void:
	check(collection.all_definitions().size() >= 12, "every kind of find is listed")
	check_eq(board.shown_count(), 0, "nothing on the board yet")
	console.execute("collect_all")
	check_eq(board.shown_count(), collection.all_definitions().size(), "every slot shows its find")
	console.execute("collection_clear")
	check_eq(board.shown_count(), 0, "board emptied")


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
	check_eq(board.shown_count(), 0, "not on the board until it lands")
	var config: CollectionConfig = collection.config
	await tree.create_timer(config.rise_seconds + config.fly_seconds + 0.3).timeout
	check_eq(board.shown_count(), 1, "landed on the board")
	SaveService.save_now()
	collection.load_snapshot({})
	check(not collection.has_found(find.definition.id), "forgotten")
	check(SaveService.load_into_session(), "save loads")
	check(collection.has_found(find.definition.id), "the collection comes back from the save")
	check(not GameSession.specimen.finds[0].visible, "a freed find stays out of the ice after loading")
