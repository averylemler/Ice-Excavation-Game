extends RefCounted
## Steps for tools/village_shots.gd: the bear's stand, the bear on the
## zipline, the village with one building per ice colour, the museum.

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
	var site: VillageSite = level.get_node("Village") as VillageSite
	var layout: VillageLayout = site.view.layout()
	level.add_child(_camera)
	_camera.current = true
	_camera.fov = 60.0
	for ui: Node in level.find_children("*", "CanvasLayer", true, false):
		(ui as CanvasLayer).visible = false
	var stand: Vector3 = site.stand_view.global_position
	var front_dir: Vector3 = site.stand_view.global_basis.z
	await _look(stand + front_dir * 4.5 + Vector3.UP * 1.7, stand + Vector3(0.0, 1.3, 0.0), "v00_stand")
	await _look(stand + front_dir.rotated(Vector3.UP, 1.2) * 4.5 + Vector3.UP * 1.7, stand + Vector3(0.0, 1.3, 0.0), "v00_stand_side")
	console.execute("village_sell 300 3")
	await _frames(5)
	# The bear on the zipline, half way over.
	for i: int in 600:
		if site.view.bear.global_position.y > 1.5 and site.view.bear.global_position.length() > layout.rim_distance() * 0.55:
			break
		await _frames(1)
	var bear: Vector3 = site.view.bear.global_position
	await _look(bear + Vector3(-3.0, 0.5, 4.0), bear + Vector3.UP * 1.0, "v01_zipline")
	console.execute("village_finish")
	console.execute("village_clear")
	for grade: int in 7:  # every ice colour, top to bottom
		console.execute("village_build 2 %d" % grade)
	for i: int in 6:
		console.execute("village_build 1 6")
	console.execute("village_finish")
	await _frames(5)
	var centre: Vector3 = layout.centre()
	var dir: Vector3 = centre.normalized()
	await _look(Vector3.UP * 6.0 - dir * 2.0, centre, "v02_village_from_camp")
	await _look(centre + dir * 22.0 + Vector3.UP * 14.0 + dir.cross(Vector3.UP) * 6.0, centre - dir * 3.0, "v03_village_wide")
	var p: Vector3 = layout.plot(1)
	await _look(p + Vector3(0.0, 3.0, 0.0) - dir * 6.0 + dir.cross(Vector3.UP) * 3.0, p + Vector3.UP * 0.8, "v04_buildings_close")
	var museum: Museum = level.get_node("FindBoard/Museum") as Museum
	console.execute("collect_all")
	console.execute("owl_say Welcome to the museum! Every find you free, I buy and put on display.")
	await _frames(5)
	var front: Vector3 = museum.visitor_spot()
	await _look(front + Vector3(2.6, 0.9, 0.4), museum.owl.global_position + Vector3.UP * 1.0, "v05_museum")
	await _look(Vector3(0.0, 12.0, 9.0), Vector3(0.0, 0.0, -0.5), "v06_camp_overhead")
	tree.quit()


func _look(from: Vector3, at: Vector3, name: String) -> void:
	_camera.global_position = from
	_camera.look_at(at)
	await _frames(8)
	await RenderingServer.frame_post_draw
	var img: Image = tree.root.get_viewport().get_texture().get_image()
	var path: String = _out_dir.path_join(name + ".png")
	img.save_png(path)
	print("saved ", path)


func _frames(n: int) -> void:
	for i: int in n:
		await tree.process_frame
