extends RefCounted
## Steps for tools/placing_shots.gd. Uses the local player's own camera, so
## the HUD hints and prompts are in the pictures.

var tree: SceneTree = null
var _out_dir: String = ""
var _player: PlayerController = null
var _placer: AutomationPlacer = null
var _terrain: PitTerrain = null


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
	var loading: LoadingScreen = level.get_node("%LoadingScreen") as LoadingScreen
	await _frames(5)
	while loading.is_open():
		await tree.process_frame
	_terrain = GameSession.ice.block as PitTerrain
	var console: CheatConsole = level.get_node("%CheatConsole") as CheatConsole
	for line: String in ["cold_off", "cave_ins_off"]:
		console.execute(line)
	for id: StringName in [&"lampposts", &"hole_covers", &"rim_bridge", &"decor_snowmen", &"rappel_hooks"]:
		GameSession.upgrades.host_unlock(id)
	_player = level.find_children("*", "PlayerController", true, false)[0] as PlayerController
	_placer = level.find_children("*", "AutomationPlacer", true, false)[0] as AutomationPlacer
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	var plans: BlueprintService = GameSession.blueprints
	var pit: PitConfig = GameSession.pit.config
	var c: Vector2 = PitOutline.centre(pit)
	var spot: Vector3 = _terrain.to_global(Vector3(c.x, _terrain.surface_y(), c.y + PitOutline.radius_at(pit, PI * 0.5) - 6.0))
	var side: Vector3 = Vector3(2.6, 0.0, 0.0)
	# 1. A lamppost's blueprint where you look, the flat ice around it.
	await _stand(spot + Vector3(0.0, 0.05, -4.0), spot + Vector3.UP * 0.8)
	_placer.start(&"lamppost")
	await _shot("p01_lamppost_follows_mouse")
	# 2. Placed and half filled with ice.
	_placer.click()
	_placer.stop()
	GameSession.inventory.host_add_ice(Net.local_peer_id(), plans.kind(&"lamppost").litres * 0.5)
	plans.request_fill(plans.blueprints[0]["id"] as int)
	await _stand(spot + Vector3(0.4, 0.05, -2.3), spot + Vector3.UP * 1.0)
	await _frames(60)
	await _shot("p02_lamppost_half_filled")
	plans.host_finish_all()
	# 3. A hole cover on flat ice: red, and why.
	var hole: Vector3 = spot + side * 1.5
	await _stand(hole + Vector3(0.0, 0.05, -3.0), hole)
	_placer.start(&"hole_cover")
	await _shot("p03_cover_no_hole")
	# 4. Over a hole.
	for i: int in 6:
		var op: CarveOp = CarveOp.create(_terrain.to_local(hole) + Vector3.DOWN * (0.4 + 0.5 * i), 0.95, 0.0, 0, 0.0, 0.0)
		op.tier = CarveOp.ROBOT_TIER
		GameSession.ice.host_machine_carve(op)
	_terrain.rebuild_all_now()
	await _frames(5)
	await _shot("p04_cover_over_hole")
	_placer.click()
	_placer.stop()
	plans.host_finish_all()
	# 5. and 6. Shut and open, with the prompt.
	await _stand(hole + Vector3(0.0, 0.05, -2.0), hole)
	await _shot("p05_cover_shut")
	GameSession.building.request_toggle(GameSession.building.pieces.size() - 1)
	_player.camera.look_at(hole + Vector3(0.0, 0.7, 1.2))
	await _frames(5)
	await _shot("p06_cover_open")
	# 7. A ladder in a second hole.
	var pitfall: Vector3 = spot - side * 1.5
	for i: int in 8:
		var op: CarveOp = CarveOp.create(_terrain.to_local(pitfall) + Vector3.DOWN * (0.4 + 0.5 * i), 1.5, 0.0, 0, 0.0, 0.0)
		op.tier = CarveOp.ROBOT_TIER
		GameSession.ice.host_machine_carve(op)
	_terrain.rebuild_all_now()
	await _stand(pitfall + Vector3(0.0, 0.05, -2.2), pitfall + Vector3(0.0, -1.5, 1.4))
	_placer.start(&"ladder")
	await _shot("p07_ladder")
	_placer.start(&"rappel_rope")
	await _shot("p08_rope")
	# 9. A bridge from the camp deck.
	await _stand(Vector3(3.6, pit.deck_height, 0.8), Vector3(10.0, 0.0, 1.6))
	_placer.start(&"bridge")
	await _shot("p09_bridge")
	_placer.stop()
	await _stand(spot + Vector3(1.0, 0.05, -2.5), spot + Vector3(1.2, 0.6, 1.5))
	_placer.start(&"snowman")
	await _shot("p10_snowman")
	_placer.stop()
	(level.get_node("Ui") as PitSiteUi).build_menu.open()
	await _shot("p11_build_menu")
	tree.quit()


func _stand(feet: Vector3, target: Vector3) -> void:
	_player.set_physics_process(false)
	_player.global_position = feet
	_player.rotation = Vector3(0.0, atan2(feet.x - target.x, feet.z - target.z), 0.0)
	_player.camera.look_at(target)
	await _frames(4)


func _frames(n: int) -> void:
	for i: int in n:
		await tree.process_frame


func _shot(name: String) -> void:
	await _frames(4)
	await tree.physics_frame
	await _frames(2)
	await RenderingServer.frame_post_draw
	tree.root.get_viewport().get_texture().get_image().save_png(_out_dir.path_join(name + ".png"))
	print("saved ", name)
