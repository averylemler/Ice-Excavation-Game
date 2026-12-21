extends RefCounted
## Steps for tools/hopper_shots.gd.

var tree: SceneTree = null
var _out_dir: String = ""


## Takes every shot, then quits.
func run(p_tree: SceneTree, out_dir: String) -> void:
	tree = p_tree
	_out_dir = out_dir
	SaveService.save_dir = "user://screenshot_saves"
	SaveService.delete_save()
	DirAccess.make_dir_recursive_absolute(_out_dir)
	PitLaunch.new_pit_size = 0
	var level: Node3D = (load("res://levels/pit_site.tscn") as PackedScene).instantiate() as Node3D
	tree.root.add_child(level)
	await _frames(10)
	(GameSession.ice.block as PitTerrain).rebuild_all_now()
	await _frames(20)
	var console: CheatConsole = level.get_node("%CheatConsole") as CheatConsole
	for command: String in ["cold_off", "cave_ins_off", "give_automation", "bear_hire", "bear_hire", "bear_hire"]:
		console.execute(command)
	var terrain: PitTerrain = GameSession.ice.block as PitTerrain
	var pit: PitConfig = GameSession.pit.config
	var hopper: HopperService = GameSession.hopper
	for i: int in 3:
		var angle: float = PI * (0.92 + i * 0.08)
		var flat: Vector2 = PitOutline.centre(pit) + Vector2(cos(angle), sin(angle)) * (PitOutline.radius_at(pit, angle) + 4.0)
		hopper.host_build(terrain.to_global(Vector3(flat.x, terrain.surface_y(), flat.y)), PI * 0.5)
	hopper.names.request_rename(3, "Deep end")
	var workers: WorkerService = GameSession.workers
	for i: int in 2:
		workers.request_assign(i, WorkerService.Role.HAULER)
	workers.request_haul_to(0, 2)
	workers.request_haul_to(1, 3)
	var camera: Camera3D = Camera3D.new()
	level.add_child(camera)
	camera.current = true
	var middle: Vector3 = hopper.hoppers[1]["pos"]
	camera.global_position = middle + Vector3(9.0, 3.2, 1.0)
	camera.look_at(middle + Vector3.UP * 2.0)
	await _frames(20)
	await _shot("n01_hopper_signs")
	var automation: PitSiteAutomation = level.get_node("Automation") as PitSiteAutomation
	automation.roster.open(0)
	await _frames(10)
	await _shot("n02_bear_list")
	(automation.roster._list.get_child(0).find_child("HaulTo", true, false) as OptionButton).show_popup()
	await _frames(10)
	await _shot("n03_pick_a_hopper")
	(automation.roster._list.get_child(0).find_child("HaulTo", true, false) as OptionButton).get_popup().hide()
	automation.rename_box.open(2)
	await _frames(10)
	await _shot("n04_rename_box")
	tree.quit()


func _frames(n: int) -> void:
	for i: int in n:
		await tree.process_frame


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var path: String = _out_dir.path_join(name + ".png")
	tree.root.get_viewport().get_texture().get_image().save_png(path)
	print("saved ", path)
