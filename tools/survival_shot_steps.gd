extends RefCounted
## Steps for tools/survival_shots.gd: the sleeping bag (tent hidden) at dusk,
## the sleep screen, and the game-over card after freezing.

var tree: SceneTree = null
var _out_dir: String = ""
var _player: PlayerController = null


## Starts a pit, takes the shots, then quits.
func run(p_tree: SceneTree, out_dir: String) -> void:
	tree = p_tree
	_out_dir = out_dir
	SaveService.save_dir = "user://survival_shot_saves"
	SaveService.delete_save()
	DirAccess.make_dir_recursive_absolute(_out_dir)
	var level: Node3D = (load("res://levels/pit_site.tscn") as PackedScene).instantiate() as Node3D
	tree.root.add_child(level)
	await _frames(10)
	GameSession.pit.host_start_pit(4242)
	(GameSession.ice.block as PitTerrain).rebuild_all_now()
	await _frames(60)
	_player = (level.get_node("%PlayerSpawner") as PlayerSpawner).get_local_player()
	_player.set_physics_process(false)
	var survival: PitSiteSurvival = level.get_node("Survival") as PitSiteSurvival
	var clock: DayNightService = GameSession.day_night
	clock.request_set_speed(0.0)
	clock.request_set_time(700.0)
	var bag: Vector3 = survival.bag.global_position
	var tent: Node3D = level.get_node("Props/Camp/Tent") as Node3D
	tent.visible = false  # the tent's canvas hides the bag from outside
	await _view(bag + Vector3(2.0, 1.4, 0.8), bag, "s1_sleeping_bag_tent_hidden")
	tent.visible = true
	await _view(bag + Vector3(5.5, 2.2, 5.5), bag + Vector3(0.0, 1.0, 0.0), "s2_tent_from_outside")
	clock.request_set_time(1000.0)
	survival.sleep_view.sleep_now()
	await tree.create_timer(0.7).timeout
	await _shot("s3_going_to_sleep")
	await tree.create_timer(survival.CONFIG.fade_seconds + 0.3).timeout
	await _shot("s4_good_morning")
	await tree.create_timer(3.0).timeout
	survival.death.die(&"cold")
	await tree.create_timer(survival.CONFIG.death_fade_seconds + 0.8).timeout
	await _shot("s5_game_over")
	tree.paused = false
	tree.quit()


func _view(from: Vector3, at: Vector3, name: String) -> void:
	_player.global_position = from - (_player.camera.global_position - _player.global_position)
	_player.camera.look_at(at)
	await _frames(20)
	await _shot(name)


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var path: String = _out_dir.path_join(name + ".png")
	tree.root.get_viewport().get_texture().get_image().save_png(path)
	print("saved ", path)


func _frames(n: int) -> void:
	for i: int in n:
		await tree.process_frame
