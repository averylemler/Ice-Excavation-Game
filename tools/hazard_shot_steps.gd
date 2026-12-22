extends RefCounted
## Steps for tools/hazard_shots.gd.

var tree: SceneTree = null
var _out_dir: String = ""


## Takes every shot, then quits.
func run(p_tree: SceneTree, out_dir: String) -> void:
	tree = p_tree
	_out_dir = out_dir
	SaveService.save_dir = "user://screenshot_saves"
	SaveService.delete_save()
	DirAccess.make_dir_recursive_absolute(_out_dir)
	var title: Control = (load("res://levels/title_screen.tscn") as PackedScene).instantiate() as Control
	tree.root.add_child(title)
	await _frames(5)
	for b: Node in title.find_children("*", "Button", true, false):
		if (b as Button).text == "Co-op with a friend":
			(b as Button).pressed.emit()
	await _frames(5)
	await _shot("10_title_coop")
	title.queue_free()
	var level: Node3D = (load("res://levels/pit_site.tscn") as PackedScene).instantiate() as Node3D
	tree.root.add_child(level)
	await _frames(10)
	GameSession.pit.host_start_pit(4242)
	var terrain: PitTerrain = GameSession.ice.block as PitTerrain
	terrain.rebuild_all_now()
	await _frames(40)
	var player: PlayerController = (level.get_node("%PlayerSpawner") as PlayerSpawner).get_local_player()
	var console: CheatConsole = level.get_node("%CheatConsole") as CheatConsole
	var hazards: PitSiteHazards = level.get_node("Hazards") as PitSiteHazards
	console.execute("cold_off")
	console.execute("cave_ins_off")
	var cave: Dictionary = GameSession.caves.caves[1]
	var chest: Vector3 = cave["chest"]
	var rooms: Array = cave["rooms"]
	var far: Vector4 = rooms[rooms.size() - 1]
	player.teleport_to(terrain.to_global(Vector3(far.x, (cave["floor"] as float) + 0.05, far.z)))
	player.look_at(terrain.to_global(chest) + Vector3.UP * 1.0, Vector3.UP)
	player.rotation.x = 0.0
	player.rotation.z = 0.0
	player.head.rotation.x = -0.25
	await _frames(30)
	await _shot("11_cave_chest")
	GameSession.caves.request_open(1)
	await _frames(5)
	await _shot("12_chest_opened")
	console.execute("unlock_upgrade support_beams")
	var spot: Vector3 = player.global_position + (-player.global_basis.z) * 1.2
	GameSession.cave_ins.host_build_beam(spot, 2.5)
	await _frames(10)
	await _shot("13_support_beam")
	console.execute("cold_off")
	hazards.cold.set_warmth(8.0)
	await _frames(5)
	await _shot("14_cold")
	tree.quit()


func _frames(n: int) -> void:
	for i: int in n:
		await tree.process_frame


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = tree.root.get_viewport().get_texture().get_image()
	var path: String = _out_dir.path_join(name + ".png")
	img.save_png(path)
	print("saved ", path)
