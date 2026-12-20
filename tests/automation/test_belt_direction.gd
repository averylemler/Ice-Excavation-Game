extends TestCase
## Conveyor belt arrows point the way the ice rides: from where you first
## pressed N to where you pressed it again, or away from the hopper for a
## belt in the line laid the other way round. Laying a belt shows a start
## post and a see-through belt with arrows. See BUGS B-036.

var level: Node3D = null
var hopper: HopperService = null
var conveyor: ConveyorService = null
var terrain: PitTerrain = null
var view: AutomationView = null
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
	terrain = level.find_children("*", "PitTerrain", true, false)[0] as PitTerrain
	await wait_for_loading_screen(level)
	view = level.find_children("*", "AutomationView", true, false)[0] as AutomationView
	placer = level.find_children("*", "AutomationPlacer", true, false)[0] as AutomationPlacer
	for id: StringName in [&"ice_robot", &"ice_hopper", &"conveyor_line"]:
		GameSession.upgrades.host_unlock(id)


func after_each() -> void:
	SaveService.delete_save()
	level.queue_free()
	await wait_frames(2)


# World point on the surface `out` metres outside the rim on the -x side.
func _yard(out: float, along: float = 0.0) -> Vector3:
	var pit: PitConfig = GameSession.pit.config
	var c: Vector2 = PitOutline.centre(pit)
	var r: float = PitOutline.radius_at(pit, PI) + out
	return terrain.to_global(Vector3(c.x - r, terrain.surface_y(), c.y + along))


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
	var line: Dictionary = AutomationLine.trace(Vector3.ZERO, belts, Vector3(5.0, 0.0, 5.0), true, 0.3)
	var flows: Array[Dictionary] = AutomationLine.flow(belts, line)
	check_eq(flows.size(), 3, "one flow per belt")
	check_eq(flows[0]["from"], Vector3(1.0, 0.0, 0.0), "backwards belt runs away from the hopper")
	check_eq(flows[0]["to"], Vector3(5.0, 0.0, 0.0), "... to its far end")
	check_eq([flows[0]["live"], flows[1]["live"]], [true, true], "line belts are live")
	check_eq(flows[1]["from"], Vector3(5.0, 0.0, 0.0), "forwards belt keeps its way")
	check_eq(flows[2]["from"], Vector3(20.0, 0.0, 0.0), "loose belt runs from its start")
	check_eq(flows[2]["live"], false, "loose belt is not live")
	var empty: Array[Dictionary] = AutomationLine.flow(belts, {})
	check_eq([empty[0]["from"], empty[0]["live"]], [Vector3(5.0, 0.0, 0.0), false], "no line: every belt a -> b")


func test_block_line_belts_run_from_the_compactor_to_the_shop() -> void:
	# The compactor-to-shop belts kept the way they were laid and said "not joined".
	var belts: Array[Dictionary] = [
		{"a": Vector3(0.0, 0.0, 3.7), "b": Vector3(0.0, 0.0, 0.5)},  # hopper line, laid backwards
		{"a": Vector3(6.0, 0.0, 5.0), "b": Vector3(0.5, 0.0, 5.0)},  # block line, laid backwards
	]
	var compactor: Vector3 = Vector3(0.0, 0.0, 5.0)
	var store: Vector3 = Vector3(7.0, 0.0, 5.0)
	var lines: Dictionary = AutomationLine.trace_all(Vector3.ZERO, belts, compactor, true, store, 0.6)
	check(lines["blocks"]["connected"] as bool, "the block line reaches the shop")
	var flows: Array[Dictionary] = AutomationLine.flow_all(belts, [lines["line"], lines["blocks"]])
	check_eq([flows[0]["live"], flows[1]["live"]], [true, true], "both lines' belts are live")
	check_eq(flows[1]["from"], Vector3(0.5, 0.0, 5.0), "block belt runs away from the compactor")
	check_eq(flows[1]["to"], Vector3(6.0, 0.0, 5.0), "... towards the shop")


func test_arrow_tips_point_forward() -> void:
	# B-036: each arrow's arms met at the back, so it pointed at the belt's start.
	var arrows: BeltArrows = BeltArrows.new()
	view.add_child(arrows)
	arrows.setup(3.0, AutomationModels.material("arrow_live"), 0.0)
	check(arrows.count() >= 2, "several arrows on a 3 m belt")
	var mark: Node3D = arrows.get_child(0) as Node3D
	for arm: Node in mark.get_children():
		check((arm as Node3D).position.z > 0.0, "arms lean back, so the point leads (-Z)")
	check(arrows.pointing().is_equal_approx(Vector3.FORWARD), "arrows point along -Z")
	arrows.queue_free()


func test_laid_belt_points_from_first_press_to_second() -> void:
	hopper.request_place(_yard(4.0), 0.0)
	var start: Vector3 = _yard(8.0, -2.0)
	var end: Vector3 = _yard(8.0, 3.0)
	_aim_at(start)
	placer.place_belt()
	check(placer.is_laying_belt(), "first press starts a belt")
	_aim_at(end)
	placer._process(0.0)
	var ghost: Node3D = placer.preview()
	check(ghost.visible, "see-through belt shows while laying")
	var ghost_dir: Vector3 = (ghost.get_node("Arrows") as BeltArrows).pointing()
	check(ghost_dir.dot(_flat_dir(start, end)) > 0.95, "preview arrows point from start to end")
	placer.place_belt()
	check(not placer.is_laying_belt() and not ghost.visible, "second press lays it")
	check_eq(conveyor.belts.size(), 1, "one belt laid")
	await wait_frames(2)
	var arrows: BeltArrows = view.belt_arrows(0)
	check(arrows != null, "belt has arrows")
	if arrows != null:
		check(arrows.pointing().dot(_flat_dir(start, end)) > 0.95, "laid belt's arrows point from first press to second")


func test_belt_in_the_line_points_away_from_the_hopper_and_slides() -> void:
	var at: Vector3 = _yard(4.0)
	hopper.request_place(at, 0.0)
	var far: Vector3 = _yard(4.0, 6.0)
	conveyor.request_place_belt(far, at + Vector3(0.0, 0.0, 1.0))  # laid toward the hopper
	await wait_frames(2)
	var arrows: BeltArrows = view.belt_arrows(0)
	check(arrows != null, "belt has arrows")
	if arrows == null:
		return
	check(arrows.pointing().dot(_flat_dir(at, far)) > 0.95, "ice rides away from the hopper, and the arrows say so")
	var before: float = (arrows.get_child(0) as Node3D).position.z
	arrows._process(0.2)
	check(not is_equal_approx((arrows.get_child(0) as Node3D).position.z, before), "arrows slide on a live belt")
