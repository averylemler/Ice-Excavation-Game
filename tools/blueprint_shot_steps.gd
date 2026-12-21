extends RefCounted
## Steps for tools/blueprint_shots.gd.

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
	var terrain: PitTerrain = GameSession.ice.block as PitTerrain
	terrain.rebuild_all_now()
	await _frames(20)
	var console: CheatConsole = level.get_node("%CheatConsole") as CheatConsole
	console.execute("cold_off")
	console.execute("cave_ins_off")
	console.execute("give_automation")
	GameSession.upgrades.host_unlock(&"trading_chute")
	GameSession.economy.host_add_money(100000, &"screenshots")
	level.add_child(_camera)
	_camera.current = true
	_camera.far = 400.0
	var pit: PitConfig = GameSession.pit.config
	var town: Vector3 = VillageLayout.new(GameSession.village.config, pit).centre()
	var shop: Vector3 = GameSession.workers.shop_world()
	var y: float = terrain.global_position.y + terrain.surface_y()
	# 1. From the middle of the pit, facing Bearville: the shop is on its right.
	_look(Vector3(0.0, y + 9.0, 0.0) - Vector3(town.x, 0.0, town.z).normalized() * 6.0, Vector3(town.x, y, town.z))
	await _frames(20)
	await _shot("b01_shop_right_of_bearville")
	# A yard to the left of the shop, outside the rim.
	var c: Vector2 = PitOutline.centre(pit)
	var shop_angle: float = atan2(shop.z - c.y, shop.x - c.x)
	var angle: float = shop_angle - 0.35
	var out: Vector3 = Vector3(cos(angle), 0.0, sin(angle))
	var side: Vector3 = out.cross(Vector3.UP)
	var rim: float = PitOutline.radius_at(pit, angle)
	var base: Vector3 = Vector3(c.x, y, c.y) + out * (rim + 5.0)
	var hopper: HopperService = GameSession.hopper
	var conveyor: ConveyorService = GameSession.conveyor
	var blueprints: BlueprintService = GameSession.blueprints
	# 2. Blueprints: a hopper half filled with ice, a compactor and a belt still empty.
	var peer: int = Net.local_peer_id()
	blueprints.request_place(&"hopper", base, base, angle)
	var hid: int = blueprints.blueprints[0]["id"]
	var need: float = blueprints.blueprints[0]["need"]
	GameSession.inventory.host_add_ice(peer, need * 0.55)
	blueprints.request_fill(hid)
	var comp: Vector3 = base + side * 7.0
	blueprints.request_place(&"compactor", comp, comp, angle)
	blueprints.request_place(&"belt", AutomationLine.port(base, comp, 1.35), AutomationLine.port(comp, base, 1.0), 0.0)
	_look(base + side * 2.5 + out * 6.0 + Vector3.UP * 3.0, base + side * 2.5 + Vector3.UP * 1.0)
	for i: int in 80:
		await _frames(1)
	await _shot("b02_blueprints_filling_from_the_bottom")
	blueprints.host_finish_all()
	# 3. Two conveyor systems: hopper -> compactor -> Trading Chute, and a
	# second hopper straight to the same chute.
	var chute: Vector3 = comp + side * 6.0 + out * 3.0
	conveyor.host_build_chute(chute, angle)
	conveyor.host_build_belt(AutomationLine.port(comp, chute, 1.0), AutomationLine.port(chute, comp, 1.0))
	var h2: Vector3 = chute + out * 6.5
	hopper.host_build(h2, angle)
	conveyor.host_build_belt(AutomationLine.port(h2, chute, 1.35), AutomationLine.port(chute, h2, 1.0))
	for at: Vector3 in [base, h2]:
		hopper.host_add(400.0, 400.0, at)
	_look(comp + side * 3.0 + out * 15.0 + Vector3.UP * 9.0, comp + side * 3.0 + out * 2.0)
	for i: int in 60:
		await _frames(3)
	await _shot("b03_two_systems_to_a_trading_chute")
	print(GameSession.conveyor.debug_lines())
	tree.quit()


func _look(from: Vector3, at: Vector3) -> void:
	_camera.global_position = from
	_camera.look_at(at, Vector3.UP)


func _frames(n: int) -> void:
	for i: int in n:
		await tree.process_frame


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = tree.root.get_viewport().get_texture().get_image()
	var path: String = _out_dir.path_join(name + ".png")
	img.save_png(path)
	print("saved ", path)
