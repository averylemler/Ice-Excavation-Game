extends RefCounted
## Steps for tools/lan_test.gd. Prints "RESULT ..." lines that lan_test.sh compares.

var tree: SceneTree = null
var level: Node3D = null


func run(p_tree: SceneTree, role: String) -> void:
	tree = p_tree
	SaveService.save_dir = "user://lan_test_%s" % role
	SaveService.delete_save()
	level = (load("res://levels/pit_site.tscn") as PackedScene).instantiate() as Node3D
	tree.root.add_child(level)
	await _wait(0.5)
	var coop: CoopService = level.get_node("%CoopService") as CoopService
	if role == "host":
		await _run_host(coop)
	else:
		await _run_client(coop)
	tree.quit()


func _run_host(coop: CoopService) -> void:
	GameSession.economy.host_add_money(100, &"cheat")
	var console: CheatConsole = level.get_node("%CheatConsole") as CheatConsole
	console.execute("unlock_tools")
	GameSession.pit.host_start_pit(4242)
	(GameSession.ice.block as PitTerrain).rebuild_all_now()
	# Two hoppers and a hauler for the client to rename and send (Avery).
	GameSession.hopper.host_build(Vector3(40.0, 0.0, 0.0), 0.0)
	GameSession.hopper.host_build(Vector3(45.0, 0.0, 0.0), 0.0)
	GameSession.hopper.names.request_rename(1, "Host's hopper")
	console.execute("bear_hire")
	GameSession.workers.request_assign(0, WorkerService.Role.HAULER)
	# Line machines the client gets when joining, one with ice in it, a sculpture.
	var machines: LineMachineService = GameSession.line_machines
	GameSession.economy.host_add_money(20000, &"cheat")
	GameSession.upgrades.host_unlock(&"belt_splitter")
	machines.host_build(LineMachineList.SORTER, Vector3(40.0, 0.0, 10.0), 0.0)
	machines.host_build(LineMachineList.SILO, Vector3(45.0, 0.0, 10.0), 0.0)
	machines.host_build(LineMachineList.POLISHER, Vector3(50.0, 0.0, 10.0), 0.0)
	machines.host_arrive("b:2", IceLoad.loose(600.0, 600.0))
	GameSession.workers.artist.host_give()
	coop.request_host()
	print("STEP host: ", coop.status)
	var t0: int = Time.get_ticks_msec()
	while Net.get_peers().size() < 2 and Time.get_ticks_msec() - t0 < 180000:
		await tree.process_frame
	print("STEP host: peers ", Net.get_peers())
	var me: PlayerController = level.get_node("Players/1") as PlayerController
	me.teleport_to(Vector3(3.0, 0.05, 4.0))  # the client should see us here
	me.tool_user.equip(&"chisel")  # ...holding a chisel
	# The host chips too, while the client is connected.
	for i: int in 5:
		_chip(0.2 + i * 0.1, 0.2)
		await _wait(0.4)
	# The client loads the dig (slow headless), then chips 10 times and sells.
	t0 = Time.get_ticks_msec()
	while GameSession.ice.total_carves < 15 and Time.get_ticks_msec() - t0 < 120000:
		await tree.process_frame
	await _wait(2.5)
	print("STEP host: peer packs ", GameSession.inventory.get_snapshot())
	_result("host")
	t0 = Time.get_ticks_msec()
	while Net.get_peers().size() > 1 and Time.get_ticks_msec() - t0 < 30000:
		await tree.process_frame  # stay up until the client is done


func _run_client(coop: CoopService) -> void:
	# The host builds its pit first (tens of seconds headless): keep trying.
	var t0: int = Time.get_ticks_msec()
	while not coop.status.begins_with("Joined") and Time.get_ticks_msec() - t0 < 180000:
		if not Net.is_online():
			coop.request_join("127.0.0.1")
		await _wait(1.0)
	print("STEP client: ", coop.status, " id ", Net.local_peer_id(), " sync ", coop.last_sync_bytes, " bytes")
	await _wait(1.0)
	await _use_line_machines()
	for i: int in 10:
		_chip(1.4, 0.1 + i * 0.06)
		await _wait(0.35)
	await _wait(0.5)
	GameSession.hopper.names.request_rename(2, "Client's hopper")
	GameSession.workers.request_haul_to(0, 2)
	print("STEP client: pack ", GameSession.inventory.get_litres(Net.local_peer_id()))
	GameSession.economy.request_sell()
	await _wait(3.0)
	print("STEP client: pack after selling ", GameSession.inventory.get_litres(Net.local_peer_id()))
	var players: int = level.get_node("Players").get_child_count()
	var host_player: Node3D = level.get_node_or_null("Players/1") as Node3D
	var seen: Vector3 = host_player.global_position if host_player != null else Vector3.INF
	print("STEP client: players visible ", players, ", host player at ", seen.snapped(Vector3.ONE * 0.1))
	_result("client")


## The client sets a sorter's belt, carries ice from the silo into a Belt
## Splitter's blueprint of its own until it stands, and sells the sculpture.
func _use_line_machines() -> void:
	var machines: LineMachineService = GameSession.line_machines
	var plans: BlueprintService = GameSession.blueprints
	machines.request_route(1, 0, 2)
	var at: Vector3 = Vector3(40.0, 0.0, 16.0)
	plans.request_place(&"splitter", at, at, 0.0)
	await _wait(0.5)
	for i: int in 12:
		if plans.blueprints.is_empty():
			break
		machines.request_take(2)
		await _wait(0.3)
		plans.request_fill(plans.blueprints[0]["id"] as int)
		await _wait(0.3)
	var waiting: Array[Dictionary] = GameSession.workers.artist.waiting()
	print("STEP client: machines %d, blueprints left %d, sculptures to sell %d" % [machines.machines.size(), plans.blueprints.size(), waiting.size()])
	if not waiting.is_empty():
		GameSession.workers.artist.request_sell(waiting[0]["id"] as int)


# What this PC knows of the line machines: kinds, ice, the sorter's first
# route, blueprints and sculptures left.
func _line_machines() -> String:
	var machines: LineMachineService = GameSession.line_machines
	var parts: PackedStringArray = PackedStringArray()
	for m: Dictionary in machines.machines:
		parts.append("%s%.0f" % [m["kind"], m["litres"]])
	var routes: PackedInt32Array = machines.machine(1).get("routes", PackedInt32Array([-1]))
	return "%s/route%d/plans%d/art%d" % ["+".join(parts), routes[0], GameSession.blueprints.blueprints.size(),
		GameSession.workers.artist.sculptures.size()]


## Chips the pit's top at (x, z) metres from a spot 7.5 m west of the camp's
## centre (inside the rim, off the deck), like ToolUser does (ice pick).
func _chip(x: float, z: float) -> void:
	var terrain: PitTerrain = GameSession.ice.block as PitTerrain
	var camp: Vector2 = GameSession.pit.config.camp_center
	var top: Vector3 = terrain.to_global(Vector3(camp.x - 7.5 + x, terrain.surface_y(), camp.y + z))
	GameSession.ice.request_carve(top, Vector3.DOWN, &"ice_pick")


func _result(role: String) -> void:
	var ice: PackedByteArray = (GameSession.ice.block as PitTerrain).to_bytes()
	var host_player: Node3D = level.get_node_or_null("Players/1") as Node3D
	var at: Vector3 = host_player.global_position.snapped(Vector3.ONE * 0.5) if host_player != null else Vector3.INF
	var held: String = String((host_player as PlayerController).tool_user.tool.id) if host_player != null else "?"
	var names: HopperNames = GameSession.hopper.names
	var hauler: String = "none" if GameSession.workers.bears.is_empty() else names.name_of(GameSession.workers.haul_hopper(0))
	print("RESULT %s machines=%s hoppers=%s/%s hauler_to=%s host_player=%s holding=%s pit=%d ice=%d carves=%d money=%d peers=%d" % [role, _line_machines(), names.name_of(1), names.name_of(2), hauler, at, held, GameSession.pit.seed,
		hash(ice), GameSession.ice.total_carves, GameSession.economy.get_money(), Net.get_peers().size()])


func _wait(seconds: float) -> void:
	await tree.create_timer(seconds).timeout
