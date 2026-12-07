extends TestCase
## Scanner (R) and rescue tether (T) in the open pit.

var level: Node3D = null
var terrain: PitTerrain = null
var player: PlayerController = null


func before_each() -> void:
	SaveService.save_dir = "user://test_saves"
	level = (load("res://levels/pit_site.tscn") as PackedScene).instantiate() as Node3D
	tree.root.add_child(level)
	await wait_frames(3)
	GameSession.pit.host_start_pit(4242)
	terrain = GameSession.ice.block as PitTerrain
	player = level.find_child("1", true, false) as PlayerController
	await wait_frames(2)


func after_each() -> void:
	SaveService.delete_save()
	level.queue_free()
	await wait_frames(2)


func test_scanner_lights_up_nearby_finds() -> void:
	var scanner: Scanner = level.get_node("Scanner") as Scanner
	var refused: Array[String] = []
	scanner.scan_refused.connect(func(reason: String) -> void: refused.append(reason))
	scanner.scan()
	check_eq(refused.size(), 1, "no scanner bought yet: refused")
	GameSession.upgrades.host_unlock(&"scanner_1")
	var mound: AABB = GameSession.pit.mounds[0]
	player.teleport_to(terrain.to_global(mound.get_center() + Vector3(0.0, 1.0, 2.5)))
	scanner.scan()
	check(scanner.last_count >= 1, "the mound's find lights up (%d)" % scanner.last_count)
	check(scanner.get_child_count() > 0, "glowing copies of the find's meshes")
	check(scanner.last_count < GameSession.specimen.finds.size(), "8 m does not reach every find")
	scanner.scan()
	check_eq(refused.size(), 2, "recharging after a scan")
	GameSession.upgrades.host_unlock(&"scanner_2")
	GameSession.upgrades.host_unlock(&"scanner_3")
	scanner.scan(true)
	check_eq(scanner.last_count, GameSession.specimen.finds.size(), "the deep scanner sees every find")


func test_tether_pulls_you_up_to_camp() -> void:
	var tether: Tether = player.get_node("Tether") as Tether
	var deck: Vector3 = (level.get_node("%SpawnPoint") as Node3D).global_position
	player.teleport_to(terrain.to_global(Vector3(30.0, terrain.surface_y() - 6.0, 30.0)))
	tether.pull()
	check(not tether.is_pulling(), "no tether bought yet")
	GameSession.upgrades.host_unlock(&"rescue_tether")
	tether.pull()
	check(tether.is_pulling(), "winch pulling")
	for i: int in 180:
		await tree.physics_frame
		if not tether.is_pulling():
			break
	check(not tether.is_pulling(), "done within 3 s")
	check(player.global_position.distance_to(deck) < 0.5, "back on the camp deck")
	check(not player.noclip and player.input_enabled, "player back to normal")
