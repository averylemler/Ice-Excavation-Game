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
	console.execute("village_clear")
	var caps: PackedInt32Array = GameSession.village.config.buildings_per_layer
	for i: int in GameSession.village.max_buildings():  # every ice colour, top to bottom
		var grade: int = 0
		while grade < caps.size() - 1 and caps[grade] <= i:
			grade += 1  # the shallowest ice that may build number i
		console.execute("village_build 1 %d" % grade)
	console.execute("village_finish")
	await _frames(5)
	var centre: Vector3 = layout.centre()
	var dir: Vector3 = centre.normalized()
	var side: Vector3 = dir.cross(Vector3.UP)
	await _look(Vector3.UP * 7.0 - dir * 2.0, centre, "v02_town_from_camp")
	await _look(centre + dir * 26.0 + Vector3.UP * 20.0 + side * 8.0, centre, "v03_town_wide")
	await _look(centre - dir * 7.0 + Vector3.UP * 3.5 + side * 2.0, centre + Vector3.UP * 0.5, "v04_square_and_fire")
	await _look(centre + Vector3.UP * 38.0 - dir * 4.0, centre, "v08_town_overhead")
	await _look(centre - dir * 45.0 + Vector3.UP * 30.0 - side * 30.0, centre + dir * 8.0 + Vector3.UP * 7.0, "v09_skyline")
	var stadium: Vector3 = layout.plot(GameSession.village.config.plan.find(&"stadium"))
	await _look(stadium + (centre - stadium).normalized() * 14.0 + Vector3.UP * 14.0, stadium, "v10_stadium")
	console.execute("time night")
	await _frames(60)
	await _look(centre - dir * 21.0 + Vector3.UP * 1.8, centre + Vector3.UP * 10.0, "v11_skyline_at_night")
	console.execute("time morning")
	await _frames(60)
	var lodge: Vector3 = layout.plot(GameSession.village.config.plan.find(&"lodge"))
	await _look(centre + Vector3.UP * 2.5 - side * 1.5, lodge + Vector3.UP * 1.5, "v05_lodge_and_tower")
	var museum: Museum = level.get_node("Museum") as Museum
	console.execute("collect_all")
	console.execute("owl_say Welcome to the museum! Every find you free, I buy and put on display.")
	await _frames(5)
	var inside: Vector3 = museum.visitor_spot()
	await _look(inside + Vector3.UP * 0.9, museum.to_global(Vector3(0.0, 1.0, -12.0)), "v06_museum")
	await _look(Vector3(0.0, 12.0, 9.0), Vector3(0.0, 0.0, -0.5), "v07_camp_overhead")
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
