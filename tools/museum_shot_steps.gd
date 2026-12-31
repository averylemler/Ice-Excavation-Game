extends RefCounted
## Steps for tools/museum_shots.gd: the museum from the camp and inside (half
## the finds collected, so both shown finds and "?" stands are in the shots),
## the giant finds hall, by day and at night, its colour on each expedition, and
## the next expedition's sky.

var tree: SceneTree = null
var _out_dir: String = ""
var _camera: Camera3D = Camera3D.new()


## Takes every shot, then quits.
func run(p_tree: SceneTree, out_dir: String) -> void:
	tree = p_tree
	_out_dir = out_dir
	SaveService.save_dir = "user://screenshot_saves"
	SaveService.delete_save()
	DirAccess.make_dir_recursive_absolute(_out_dir)
	var level: Node3D = (load("res://levels/pit_site.tscn") as PackedScene).instantiate() as Node3D
	tree.root.add_child(level)
	await _frames(10)
	GameSession.pit.host_start_pit(4242)
	(GameSession.ice.block as PitTerrain).rebuild_all_now()
	await _frames(40)
	var console: CheatConsole = level.get_node("%CheatConsole") as CheatConsole
	var museum: Museum = level.get_node("Museum") as Museum
	level.add_child(_camera)
	_camera.current = true
	_camera.fov = 65.0
	for ui: Node in level.find_children("*", "CanvasLayer", true, false):
		(ui as CanvasLayer).visible = false
	var defs: Array[SpecimenDefinition] = GameSession.collection.all_definitions()
	for i: int in defs.size():
		if i % 3 != 2:  # two of every three found
			GameSession.collection.host_collect(defs[i].id, 60.0 + (i * 7) % 40)
	await _frames(5)
	var clock: DayNightService = GameSession.day_night
	clock.request_set_speed(0.0)
	clock.request_set_time(clock.config.day_seconds * 0.4)
	await tree.create_timer(1.0).timeout  # the light follows a moment later
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("sites="):
			for number: String in arg.trim_prefix("sites=").split(","):
				await _site(museum, number.to_int())
			tree.quit()
			return
	await _look(Vector3(0.0, 4.0, 0.0), museum.to_global(Vector3(0.0, 5.0, 0.0)), "m01_museum_from_camp")
	await _outside(museum, "")
	await _above()
	await _inside(museum, "")
	var hall: MuseumLayout = museum.layout()
	var side: float = hall.hall_width * 0.5
	await _look(_at(museum, 3.0, side - 3.2, 1.6), _at(museum, 8.0, side - 0.6, 1.5), "m05_tables")
	await _look(_at(museum, 3.6, -side + 3.2, 1.7), _at(museum, 7.5, -side + 5.4, 0.9), "m06_podiums")
	await _look(_at(museum, -3.0, side - 1.5, 1.8), museum.to_global(Vector3(0.0, 2.6, 0.0)), "m08_front_door_from_inside")
	for pieces: int in [2, 5]:  # the Hearthstar with some pieces, then whole
		for i: int in pieces:
			GameSession.hearthstar.request_take_piece(i)
		GameSession.hearthstar.load_snapshot(GameSession.hearthstar.get_snapshot())  # skips the ceremony
		var star: float = hall.hearthstar_spot().x
		await _look(_at(museum, -2.2, star - 5.6, 1.7), _at(museum, 0.0, star, 2.9), "m11_hearthstar_%d" % pieces)
	clock.request_set_time(clock.config.day_seconds + clock.config.night_seconds * 0.5)
	await tree.create_timer(1.0).timeout
	await _outside(museum, "_night")
	await _inside(museum, "_night")
	if OS.get_cmdline_user_args().has("museum"):  # leave out the next expedition's sky
		tree.quit()
		return
	clock.request_set_time(clock.config.day_seconds * 0.4)
	console.execute("expedition_next")
	await _frames(120)
	(GameSession.ice.block as PitTerrain).rebuild_all_now()
	await _frames(20)
	await _look(Vector3(0.0, 4.0, 6.0), Vector3(0.0, 2.0, -20.0), "m09_expedition_2_sky")
	tree.quit()


# A spot in the bent halls (world): `along` metres from the front door toward
# the giants, `x` metres off the middle line (below 0 = the pit side).
func _at(museum: Museum, along: float, x: float, y: float) -> Vector3:
	return museum.to_global(museum.bend().bent(Vector3(x, y, -museum.layout().main_length * 0.5 - along)))


# The museum's colour (and the sky) on expedition `number`.
func _site(museum: Museum, number: int) -> void:
	GameSession.expedition.load_snapshot({"number": number})
	await tree.create_timer(1.0).timeout
	await _outside(museum, "_site%d" % number)
	await _look(_at(museum, -5.0, 0.0, 1.8), _at(museum, 9.0, 0.0, 3.6), "m03_main_hall_site%d" % number)


func _outside(museum: Museum, when: String) -> void:
	await _look(museum.to_global(Vector3(10.0, 17.0, 33.0)), museum.to_global(Vector3(-3.0, 2.0, -4.0)), "m02_museum_outside" + when)


func _above() -> void:
	await _look(Vector3(0.0, 88.0, 0.5), Vector3.ZERO, "m10_from_above")


# The entrance hall, the main hall, the chandelier, and the giant finds hall.
func _inside(museum: Museum, when: String) -> void:
	var half: float = museum.layout().main_length * 0.5
	await _look(museum.to_global(Vector3(0.0, 1.7, -0.5)), _at(museum, 0.0, 0.0, 4.4), "m03_entrance" + when)
	await _look(_at(museum, -5.0, 0.0, 1.8), _at(museum, 9.0, 0.0, 3.6), "m03_main_hall" + when)
	await _look(_at(museum, -5.5, -2.0, 1.7), _at(museum, 0.0, 0.0, 7.2), "m04_chandelier" + when)
	var giants: float = museum.layout().giant_length
	await _look(_at(museum, half - 1.5, 0.0, 2.0), _at(museum, half + 14.0, 0.0, 4.2), "m07_giant_hall" + when)
	await _look(_at(museum, half + giants + 1.0, 0.0, 1.8), _at(museum, half + 4.0, 0.0, 3.5), "m12_giant_hall_back" + when)


func _look(from: Vector3, look_at: Vector3, name: String) -> void:
	_camera.global_position = from
	_camera.look_at(look_at)
	await _frames(4)
	await RenderingServer.frame_post_draw
	var img: Image = tree.root.get_viewport().get_texture().get_image()
	var path: String = _out_dir.path_join(name + ".png")
	img.save_png(path)
	print("saved ", path)


func _frames(n: int) -> void:
	for i: int in n:
		await tree.process_frame
