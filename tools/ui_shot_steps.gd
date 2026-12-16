extends RefCounted
## Steps for tools/ui_shots.gd: plays the pit through the local player's own
## camera, so the HUD, prompts and hints show what a player sees.

var tree: SceneTree = null
var _out_dir: String = ""
var _player: PlayerController = null


## Takes every shot, then quits.
func run(p_tree: SceneTree, out_dir: String) -> void:
	tree = p_tree
	_out_dir = out_dir
	SaveService.save_dir = "user://screenshot_saves"
	SaveService.delete_save()
	DirAccess.make_dir_recursive_absolute(_out_dir)
	var title: Node = (load("res://levels/title_screen.tscn") as PackedScene).instantiate()
	tree.root.add_child(title)
	await _frames(20)
	await _shot("u00_title")
	title.queue_free()
	await _frames(2)
	PitLaunch.new_pit_size = 0
	var level: Node3D = (load("res://levels/pit_site.tscn") as PackedScene).instantiate() as Node3D
	tree.root.add_child(level)
	await _frames(10)
	GameSession.pit.host_start_pit(4242)
	var terrain: PitTerrain = GameSession.ice.block as PitTerrain
	terrain.rebuild_all_now()
	await _frames(30)
	var console: CheatConsole = level.get_node("%CheatConsole") as CheatConsole
	for command: String in ["cold_off", "cave_ins_off", "add_money 2400"]:
		console.execute(command)
	_player = level.find_children("*", "PlayerController", true, false)[0] as PlayerController
	var deck: Vector3 = _player.global_position
	# 1. Arriving at camp: stats card, pit card, hints, hotbar.
	_aim(deck, deck + Vector3(3.0, 0.2, -4.0))
	await _frames(20)
	await _shot("u01_camp_hud")
	# 2. A prompt with a keycap: looking at the bear's ice stand.
	var stand: Vector3 = (level.get_node("%BearStand") as Node3D).global_position
	_player.teleport_to(stand + Vector3(0.0, 0.0, 2.2))
	await _frames(5)
	_aim(_player.global_position, stand + Vector3.UP * 0.6)
	await _frames(15)
	await _shot("u02_prompt_keycap")
	# 3. The build menu, with the automation bought.
	console.execute("give_automation")
	console.execute("give_machines")
	console.execute("give_hooks")
	console.execute("unlock_tools")
	var ui: PitSiteUi = level.get_node("Ui") as PitSiteUi
	ui.build_menu.open()
	await _frames(10)
	await _shot("u03_build_menu")
	ui.build_menu.close()
	# 4. Bears: the job board, signs over the bears, the bear list.
	console.execute("depth_reach 10")
	console.execute("add_money 100000")
	var automation: PitSiteAutomation = level.get_node("Automation") as PitSiteAutomation
	for i: int in 4:
		console.execute("bear_hire")  # builds the 3 igloos bears need first
	GameSession.workers.request_assign(1, WorkerService.Role.HAULER)
	GameSession.workers.request_assign(2, WorkerService.Role.OPERATOR)
	await _frames(5)
	var board: Vector3 = automation.worker_view.board().global_position
	_player.teleport_to(board + Vector3(2.5, 0.0, 4.0))
	await _frames(5)
	_aim(_player.global_position, board + Vector3(1.2, 1.2, 0.0))
	await _frames(20)
	await _shot("u04_job_board_and_bears")
	automation.roster.open(3)
	await _frames(10)
	await _shot("u05_bear_list")
	automation.roster.close()
	# 5. The F1 controls card.
	(level.get_node("%Hud") as Hud).toggle_controls()
	await _frames(5)
	await _shot("u06_controls")
	(level.get_node("%Hud") as Hud).toggle_controls()
	# 6. The tool shop sign and the many-tool hotbar.
	_player.teleport_to(deck)
	await _frames(5)
	_aim(deck, (level.get_node("%ShopTable") as Node3D).global_position + Vector3.UP * 0.8)
	await _frames(15)
	await _shot("u07_shop_and_hotbar")
	# 7. The Tab menu and the shop, in the new theme.
	var menu: PitMenu = level.get_node("%PitMenu") as PitMenu
	menu.open()
	await _frames(10)
	await _shot("u08_pit_menu")
	menu.close()
	var shop: ShopPanel = level.get_node("%ShopPanel") as ShopPanel
	shop.open()
	await _frames(10)
	await _shot("u09_shop")
	var shop_tabs: TabContainer = shop.find_children("*", "TabContainer", true, false)[0] as TabContainer
	shop_tabs.current_tab = 1
	await _frames(10)
	await _shot("u10_tech_tree")
	shop.close()
	tree.quit()


# Turns the player (body yaw, head pitch) to look from `from` at `at`.
func _aim(from: Vector3, at: Vector3) -> void:
	var d: Vector3 = at - (from + Vector3.UP * 1.6)
	_player.rotation.y = atan2(-d.x, -d.z)
	_player.head.rotation.x = atan2(d.y, Vector2(d.x, d.z).length())


func _frames(n: int) -> void:
	for i: int in n:
		await tree.process_frame


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = tree.root.get_viewport().get_texture().get_image()
	var path: String = _out_dir.path_join(name + ".png")
	img.save_png(path)
	print("saved ", path)
