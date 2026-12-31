extends TestCase
## The Hearthstar (Avery: every piece you find goes into the museum; once all
## five are there it lights up): pieces are taken once, show up in the
## museum's frame, the whole star shines, and it is all saved.

var level: Node3D = null
var star: HearthstarService = null


func before_each() -> void:
	SaveService.save_dir = "user://test_saves"
	SaveService.delete_save()
	level = (load("res://levels/pit_site.tscn") as PackedScene).instantiate() as Node3D
	tree.root.add_child(level)
	await wait_frames(3)
	star = GameSession.hearthstar


func after_each() -> void:
	SaveService.delete_save()
	level.queue_free()
	await wait_frames(2)


func _stand() -> HearthstarStand:
	return level.get_node("Museum").find_child("Hearthstar", true, false) as HearthstarStand


func test_pieces_fill_the_frame_and_the_whole_star_lights_up() -> void:
	check(_stand() != null, "the Hearthstar has its place in the museum")
	check_eq(_stand().shown_count(), 0, "no pieces at first")
	star.request_take_piece(0)
	star.request_take_piece(0)
	star.request_take_piece(9)
	check_eq(star.found_count(), 1, "a piece counts once, and only real ones")
	check_eq(_stand().shown_count(), 1, "it is in the frame")
	check(star.has_piece(0) and not star.has_piece(1), "the blue one")
	for i: int in 5:
		star.request_take_piece(i)
	check(star.is_whole(), "five pieces make it whole")
	star.load_snapshot(star.get_snapshot())  # skips the ceremony
	check_eq(_stand().shown_count(), 5, "all in the frame")
	check_near(_stand().lit(), 1.0, 0.001, "and it shines")
	star.host_reset()
	check_near(_stand().lit(), 0.0, 0.001, "a broken star does not")


func test_pieces_are_saved_and_old_saves_have_none() -> void:
	star.request_take_piece(1)
	star.request_take_piece(4)
	var saved: Dictionary = JSON.parse_string(JSON.stringify(star.get_snapshot())) as Dictionary
	star.host_reset()
	check_eq(star.found_count(), 0, "reset")
	star.load_snapshot(saved)
	check(star.has_piece(1) and star.has_piece(4) and star.found_count() == 2, "the same two pieces after a load")
	var sections: Dictionary = SaveService.build_save_data()["sections"]
	check(sections.has("hearthstar"), "part of the save file")
	star.load_snapshot({})
	check_eq(star.found_count(), 0, "a save from before has no pieces")


func test_you_can_walk_round_it() -> void:
	var museum: Museum = level.get_node("Museum") as Museum
	var spot: Vector3 = museum.layout().hearthstar_spot()
	check(absf(spot.x) > HearthstarStand.DAIS + 2.0, "open floor between the door and the dais")
	for table: Dictionary in museum.layout().tables:
		var at: Vector3 = table["position"]
		check(at.distance_to(spot) > HearthstarStand.DAIS + 1.8, "no table stands in its way")
