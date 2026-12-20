extends RefCounted
## Steps for tools/upgrade_look_shots.gd: builds the pit level, takes each
## shot with nothing bought ("a_" files), unlocks every upgrade, then takes
## them again ("b_" files), so the visible upgrades can be compared.

var tree: SceneTree = null
var _out_dir: String = ""
var _only: String = ""
var _camera: Camera3D = Camera3D.new()
var _level: Node3D = null


## Takes every shot, then quits.
func run(p_tree: SceneTree, out_dir: String, only: String) -> void:
	tree = p_tree
	_out_dir = out_dir
	_only = only
	SaveService.save_dir = "user://screenshot_saves"
	SaveService.delete_save()
	DirAccess.make_dir_recursive_absolute(_out_dir)
	_level = (load("res://levels/pit_site.tscn") as PackedScene).instantiate() as Node3D
	tree.root.add_child(_level)
	await _frames(10)
	GameSession.pit.host_start_pit(4242)
	(GameSession.ice.block as PitTerrain).rebuild_all_now()
	await _frames(40)
	_level.add_child(_camera)
	_camera.current = true
	_camera.fov = 65.0
	for ui: Node in _level.find_children("*", "CanvasLayer", true, false):
		(ui as CanvasLayer).visible = false
	var defs: Array[SpecimenDefinition] = GameSession.collection.all_definitions()
	for i: int in defs.size():
		if i % 3 != 2:
			GameSession.collection.host_collect(defs[i].id, 60.0 + (i * 7) % 40)
	await _frames(5)
	await _all_shots("a_")
	var console: CheatConsole = _level.get_node("%CheatConsole") as CheatConsole
	console.execute("unlock_all_upgrades")
	_build_camp()
	await _frames(10)
	await _all_shots("b_")
	GameSession.day_night.request_set_time(GameSession.day_night.config.day_seconds + 120.0)
	await _frames(30)
	await _all_shots("c_night_")
	tree.quit()


# Lampposts, a bridge and decor on and around the camp deck.
func _build_camp() -> void:
	var b: BuildingService = GameSession.building
	var deck: float = GameSession.pit.config.deck_height
	b.host_place_free(&"bridge", Vector3(2.0, deck, 0.0), PI * 0.5)
	b.host_place_free(&"bridge", Vector3(0.0, deck, -2.0), PI)
	for spot: Vector3 in [Vector3(5.0, deck, 1.6), Vector3(5.0, deck, -1.6), Vector3(-5.0, deck, 4.8)]:
		b.host_place_free(&"lamppost", spot, 0.0)
	var decor: Array[StringName] = [&"pine", &"snowman", &"bench", &"campfire", &"planter", &"bunting", &"sculpture", &"totem", &"fountain"]
	for i: int in decor.size():
		b.host_place_free(decor[i], Vector3(-4.5 + (i % 5) * 2.2, deck, 4.6 if i < 5 else -4.6), PI if i < 5 else 0.0)


func _all_shots(prefix: String) -> void:
	var museum: Museum = _level.get_node("Museum") as Museum
	var owl: Vector3 = museum.owl.global_position + Vector3.UP * 1.2
	await _look(museum.to_global(Vector3(0.0, 1.7, -0.3)), owl, prefix + "owl_from_door")
	await _look(museum.to_global(Vector3(0.0, 1.7, -1.0)), museum.to_global(Vector3(0.0, 1.0, -20.0)), prefix + "museum_hall")
	await _look(museum.to_global(Vector3(9.0, 6.0, 14.0)), museum.to_global(Vector3(0.0, 2.5, -3.0)), prefix + "museum_outside")
	await _look(museum.to_global(Vector3(-3.0, 2.2, -1.0)), museum.to_global(Vector3(3.0, 1.0, -6.0)), prefix + "museum_entrance")
	var giant: Vector3 = museum.giant_anchor.global_position
	await _look(giant + museum.global_basis * Vector3(0.0, 3.0, 9.0), giant + Vector3.UP * 5.0, prefix + "museum_giant_hall")
	var village: VillageSite = _level.get_node("Village") as VillageSite
	var town: Node3D = village.view.looks_anchor
	await _look(town.to_global(Vector3(0.0, 10.0, 18.0)), town.global_position, prefix + "bearville")
	await _look(town.to_global(Vector3(9.0, 3.0, 2.0)), town.to_global(Vector3(0.0, 1.0, -3.0)), prefix + "bearville_square")
	var stand: Node3D = _level.get_node("%BearStand") as Node3D
	await _look(stand.to_global(Vector3(1.0, 2.4, 5.5)), stand.to_global(Vector3(0.0, 1.2, 0.0)), prefix + "bear_stand")
	await _look(Vector3(-8.0, 9.0, 12.0), Vector3(0.0, 0.0, 0.0), prefix + "camp_deck")
	var camp: Node3D = _level.get_node("Props/Camp") as Node3D
	await _look(camp.to_global(Vector3(0.5, 2.2, 6.0)), camp.to_global(Vector3(-1.3, 0.6, 2.5)), prefix + "tent_stove")


func _look(from: Vector3, look_at: Vector3, name: String) -> void:
	if _only != "" and not name.contains(_only):
		return
	_camera.global_position = from
	_camera.look_at(look_at)
	await _frames(8)
	await RenderingServer.frame_post_draw
	var img: Image = tree.root.get_viewport().get_texture().get_image()
	var path: String = _out_dir.path_join(name + ".png")
	img.save_png(path)
	print("saved ", path)


func _frames(n: int) -> void:
	for i: int in n:
		await tree.process_frame
