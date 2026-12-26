extends RefCounted
## Steps for tools/museum_shots.gd: the museum from the camp and inside (half
## the finds collected, so both shown finds and "?" stands are in the shots),
## the giant finds hall, by day and at night, and the next expedition's sky.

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
	var main: float = museum.layout().main_length
	var w: float = museum.layout().hall_width
	await _look(Vector3(0.0, 4.0, 0.0), museum.to_global(Vector3(0.0, 5.0, 0.0)), "m01_museum_from_camp")
	await _look(museum.to_global(Vector3(15.0, 7.0, 21.0)), museum.to_global(Vector3(0.0, 4.5, -5.0)), "m02_museum_outside")
	await _inside(museum, main, "")
	await _look(museum.to_global(Vector3(-w * 0.5 + 3.2, 1.6, -6.0)), museum.to_global(Vector3(-w * 0.5 + 0.6, 1.7, -11.0)), "m05_tables")
	await _look(museum.to_global(Vector3(3.4, 1.7, -4.6)), museum.to_global(Vector3(5.4, 0.8, -8.0)), "m06_podiums")
	await _look(museum.to_global(Vector3(0.0, 2.6, -9.0)), museum.to_global(Vector3(0.0, 3.2, 0.0)), "m08_front_door_from_inside")
	clock.request_set_time(clock.config.day_seconds + clock.config.night_seconds * 0.5)
	await tree.create_timer(1.0).timeout
	await _look(museum.to_global(Vector3(15.0, 7.0, 21.0)), museum.to_global(Vector3(0.0, 4.5, -5.0)), "m02_museum_outside_night")
	await _inside(museum, main, "_night")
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


# The main hall from the door, the chandelier, and the giant finds hall.
func _inside(museum: Museum, main: float, when: String) -> void:
	await _look(museum.to_global(Vector3(0.0, 1.7, -0.9)), museum.to_global(Vector3(0.0, 3.6, -20.0)), "m03_main_hall" + when)
	await _look(museum.to_global(Vector3(0.0, 1.7, -main * 0.5 + 8.0)), museum.to_global(Vector3(0.0, 7.5, -main * 0.5)), "m04_chandelier" + when)
	await _look(museum.to_global(Vector3(0.0, 2.0, -main + 3.0)), museum.to_global(Vector3(0.0, 4.0, -main - 14.0)), "m07_giant_hall" + when)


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
