extends TestCase
## Conveyor belt arrows point the way the ice rides: away from the hopper on
## a connected line (however the belt was laid), from the first click to the
## next on a loose belt. The build flow (Avery: no N key): pick the belt,
## click the machine it starts from, click the ground, end on a machine.
## See BUGS B-036, B-043.

var level: Node3D = null
var hopper: HopperService = null
var conveyor: ConveyorService = null
var blueprints: BlueprintService = null
var terrain: PitTerrain = null
var yard: YardView = null
var placer: AutomationPlacer = null


func before_each() -> void:
	SaveService.save_dir = "user://test_saves"
	SaveService.delete_save()
	level = (load("res://levels/pit_site.tscn") as PackedScene).instantiate() as Node3D
	tree.root.add_child(level)
	await wait_frames(3)
	GameSession.pit.host_start_pit(4242)
	hopper = GameSession.hopper
	conveyor = GameSession.conveyor
	blueprints = GameSession.blueprints
	terrain = level.find_children("*", "PitTerrain", true, false)[0] as PitTerrain
	await wait_for_loading_screen(level)
	yard = level.find_children("*", "YardView", true, false)[0] as YardView
	placer = level.find_children("*", "AutomationPlacer", true, false)[0] as AutomationPlacer
	for id: StringName in [&"ice_robot", &"ice_hopper", &"conveyor_line", &"trading_chute", &"bigger_pack_1", &"bigger_pack_2"]:
		GameSession.upgrades.host_unlock(id)
	GameSession.economy.host_add_money(100000, &"test")


func after_each() -> void:
	SaveService.delete_save()
	level.queue_free()
	await wait_frames(2)


# World point on the surface `out` metres outside the rim on the +x side (the
# museum stands on the -x side).
func _yard(out: float, along: float = 0.0) -> Vector3:
	var pit: PitConfig = GameSession.pit.config
	var c: Vector2 = PitOutline.centre(pit)
	var r: float = PitOutline.radius_at(pit, 0.0) + out
	return terrain.to_global(Vector3(c.x + r, terrain.surface_y(), c.y + along))


func _flat_dir(from: Vector3, to: Vector3) -> Vector3:
	return Vector3(to.x - from.x, 0.0, to.z - from.z).normalized()


# Points the local player's camera at `target` from a little above it.
func _aim_at(target: Vector3) -> void:
	placer._player.camera.look_at_from_position(target + Vector3(0.6, 3.0, 0.4), target)


func test_flow_runs_away_from_the_hopper_and_loose_belts_run_a_to_b() -> void:
	var belts: Array[Dictionary] = [
		{"a": Vector3(5.0, 0.0, 0.0), "b": Vector3(1.0, 0.0, 0.0)},  # laid backwards, in the line
		{"a": Vector3(5.0, 0.0, 0.0), "b": Vector3(5.0, 0.0, 4.0)},  # laid forwards, in the line
		{"a": Vector3(20.0, 0.0, 0.0), "b": Vector3(25.0, 0.0, 0.0)},  # loose
	]
	var sinks: Array[Dictionary] = [{"key": "c:1", "pos": Vector3(5.0, 0.0, 5.0), "reach": 1.4}]
	var line: Dictionary = AutomationLine.trace_from(Vector3.ZERO, 1.6, belts, sinks, 0.3)
	check(line["connected"] as bool, "the line reaches the compactor")
	var flows: Array[Dictionary] = AutomationLine.flow_all(belts, [line])
	check_eq(flows[0]["from"], Vector3(1.0, 0.0, 0.0), "backwards belt runs away from the hopper")
	check_eq(flows[0]["to"], Vector3(5.0, 0.0, 0.0), "... to its far end")
	check_eq([flows[0]["live"], flows[1]["live"]], [true, true], "line belts are live")
	check_eq(flows[1]["from"], Vector3(5.0, 0.0, 0.0), "forwards belt keeps its way")
	check_eq([flows[2]["from"], flows[2]["live"]], [Vector3(20.0, 0.0, 0.0), false], "loose belt runs from its start, not live")


func test_a_half_traced_block_line_never_turns_the_hopper_belt_round() -> void:
	# B-043 (Avery's screenshot): the compactor's block line, traced from the
	# compactor and never reaching a shop, took the hopper's belt the other
	# way and its arrows pointed back at the hopper.
	var belts: Array[Dictionary] = [{"a": Vector3(1.4, 0.0, 0.0), "b": Vector3(6.0, 0.0, 0.0)}]
	var compactor: Dictionary = {"key": "c:1", "pos": Vector3(7.0, 0.0, 0.0), "reach": 1.4}
	var sources: Array[Dictionary] = [
		{"key": "h:1", "pos": Vector3.ZERO, "reach": 1.6, "sinks": [compactor]},
		{"key": "c:1", "pos": compactor["pos"], "reach": 1.4, "sinks": []},  # no shop or chute
	]
	var lines: Array[Dictionary] = AutomationLine.trace_network(sources, belts, 0.5)
	var flows: Array[Dictionary] = AutomationLine.flow_all(belts, lines)
	check(lines[0]["connected"] as bool, "hopper -> compactor connected")
	check_eq(flows[0]["to"], Vector3(6.0, 0.0, 0.0), "the arrows point at the compactor, the way the ice rides")


func test_arrow_tips_point_forward() -> void:
	# B-036: each arrow's arms met at the back, so it pointed at the belt's start.
	var arrows: BeltArrows = BeltArrows.new()
	yard.add_child(arrows)
	arrows.setup(3.0, AutomationModels.material("arrow_live"), 0.0)
	check(arrows.count() >= 2, "several arrows on a 3 m belt")
	var mark: Node3D = arrows.get_child(0) as Node3D
	for arm: Node in mark.get_children():
		check((arm as Node3D).position.z > 0.0, "arms lean back, so the point leads (-Z)")
	check(arrows.pointing().is_equal_approx(Vector3.FORWARD), "arrows point along -Z")
	arrows.queue_free()


func test_build_flow_starts_at_a_machine_and_ends_at_one() -> void:
	var at: Vector3 = _yard(4.0)
	hopper.host_build(at, 0.0)
	var end_at: Vector3 = _yard(4.0, 9.0)
	conveyor.host_build_compactor(end_at, 0.0)
	await wait_frames(2)
	placer.start(&"belt")
	check_eq(placer.mode(), &"belt", "picking the belt starts placing")
	_aim_at(at + Vector3.UP * 1.2)  # the hopper itself
	placer.click()
	check(placer.is_laying_belt(), "clicking the hopper starts the belt there")
	var bend: Vector3 = _yard(6.0, 4.0)
	_aim_at(bend)
	placer._process(0.0)
	var ghost: Node3D = placer.preview().belt()
	check(ghost.visible, "see-through belt shows while laying")
	var ghost_dir: Vector3 = (ghost.get_node("Arrows") as BeltArrows).pointing()
	check(ghost_dir.dot(_flat_dir(at, bend)) > 0.9, "preview arrows point away from the machine it starts at")
	placer.click()
	_aim_at(end_at + Vector3.UP * 0.8)  # the compactor
	placer.click()
	check_eq(placer.mode(), &"", "ending on a machine finishes the belt")
	check_eq(blueprints.blueprints.size(), 2, "two belt blueprints placed")
	GameSession.inventory.host_add_ice(Net.local_peer_id(), 1000.0)
	var first: int = blueprints.blueprints[0]["id"]
	blueprints.request_fill(first)
	check_eq(conveyor.belts.size(), 2, "filling one belt blueprint pours on into the next one")
	check(conveyor.hopper_connected(1), "the line runs hopper -> compactor")
	await wait_frames(2)
	var arrows: BeltArrows = yard.belt_arrows(0)
	check(arrows != null and arrows.pointing().dot(_flat_dir(at, bend)) > 0.9, "the built belt's arrows point away from the hopper")


func test_e_stops_laying_and_x_takes_a_belt_down() -> void:
	placer.start(&"belt")
	var a: Vector3 = _yard(5.0, -2.0)
	_aim_at(a)
	placer.click()
	_aim_at(_yard(5.0, 3.0))
	placer.click()
	check(placer.is_laying_belt(), "still laying after a bend on the ground")
	placer.finish_belt()
	check_eq(placer.mode(), &"", "E stops laying")
	check_eq(blueprints.blueprints.size(), 1, "one belt blueprint")
	blueprints.host_finish_all()
	check_eq(conveyor.belts.size(), 1, "built")
	await wait_frames(2)
	_aim_at(_yard(5.0, 0.5) + Vector3.UP * AutomationModels.BELT_HEIGHT)
	placer.cancel_in_view()
	check_eq(conveyor.belts.size(), 0, "X on a belt takes it down")


func test_belt_in_the_line_slides() -> void:
	var at: Vector3 = _yard(4.0)
	hopper.host_build(at, 0.0)
	var far: Vector3 = _yard(4.0, 6.0)
	conveyor.host_build_chute(far + Vector3(0.0, 0.0, 1.0), 0.0)
	conveyor.host_build_belt(far, at + Vector3(0.0, 0.0, 1.0))  # laid toward the hopper
	await wait_frames(2)
	var arrows: BeltArrows = yard.belt_arrows(0)
	check(arrows != null, "belt has arrows")
	if arrows == null:
		return
	check(arrows.pointing().dot(_flat_dir(at, far)) > 0.95, "ice rides away from the hopper, and the arrows say so")
	var before: float = (arrows.get_child(0) as Node3D).position.z
	arrows._process(0.2)
	check(not is_equal_approx((arrows.get_child(0) as Node3D).position.z, before), "arrows slide on a live belt")
