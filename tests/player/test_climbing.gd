extends TestCase
## The player can walk up carved steps and climb out of a pit they dug
## (BUGS B-005: Avery got trapped in a pit next to the penguins).

var level: Node3D = null
var player: PlayerController = null
var terrain: PitTerrain = null
## Boxes float this high above the pit, clear of the ice.
const SKY: float = 40.0
## A pit-space corner far from camp and the mounds, for digging tests.
const DIG_AT: Vector2 = Vector2(21.0, 23.0)  # inside the rim, beside the camp


func before_each() -> void:
	SaveService.save_dir = "user://test_saves"
	SaveService.delete_save()
	level = (load("res://levels/pit_site.tscn") as PackedScene).instantiate() as Node3D
	tree.root.add_child(level)
	await wait_frames(3)
	GameSession.pit.host_start_pit(4242)
	terrain = GameSession.ice.block as PitTerrain
	terrain.rebuild_all_now()
	player = _find_player(level)
	await wait_for_loading_screen(level)


func after_each() -> void:
	for action: StringName in [InputActions.MOVE_FORWARD, InputActions.MOVE_BACK, InputActions.JUMP]:
		Input.action_release(action)
	SaveService.delete_save()
	level.queue_free()
	await wait_frames(2)


func _find_player(node: Node) -> PlayerController:
	if node is PlayerController:
		return node as PlayerController
	for child: Node in node.get_children():
		var found: PlayerController = _find_player(child)
		if found != null:
			return found
	return null


## Box wall/floor on the world layer, like a crate or a carved ledge.
func _box(center: Vector3, size: Vector3) -> void:
	var body: StaticBody3D = StaticBody3D.new()
	body.collision_layer = PhysicsLayers.WORLD
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	level.add_child(body)
	body.global_position = center


## Faces the player along +X (forward is -Z in its own space).
func _face_plus_x() -> void:
	player.rotation = Vector3(0.0, -PI * 0.5, 0.0)


func _hold(actions: Array[StringName], seconds: float) -> void:
	for action: StringName in actions:
		Input.action_press(action)
	await wait_frames(int(seconds * 60.0))
	for action: StringName in actions:
		Input.action_release(action)


func test_walks_up_a_low_step_without_jumping() -> void:
	var base: Vector3 = Vector3(20.0, SKY, 20.0)
	_box(base + Vector3(0.0, -0.5, 0.0), Vector3(6.0, 1.0, 6.0))      # floor
	_box(base + Vector3(2.0, 0.2, 0.0), Vector3(2.0, 0.4, 6.0))       # 0.4 m step
	await wait_frames(2)
	player.teleport_to(base + Vector3(-1.0, 0.1, 0.0))
	_face_plus_x()
	await _hold([InputActions.MOVE_FORWARD], 1.5)
	check(player.global_position.y > base.y + 0.3, "stood on the step (y %.2f)" % player.global_position.y)


func test_climbs_out_of_a_deep_box_pit_with_jump() -> void:
	var base: Vector3 = Vector3(-20.0, SKY, 20.0)
	_box(base + Vector3(0.0, -0.5, 0.0), Vector3(8.0, 1.0, 8.0))
	_box(base + Vector3(1.5, 0.6, 0.0), Vector3(2.0, 1.2, 4.0))       # 1.2 m wall in front
	await wait_frames(2)
	player.teleport_to(base + Vector3(-0.3, 0.1, 0.0))
	_face_plus_x()
	await _hold([InputActions.MOVE_FORWARD], 0.5)
	check(player.global_position.y < base.y + 0.5, "a 1.2 m wall is not walked up")
	await _hold([InputActions.MOVE_FORWARD, InputActions.JUMP], 2.0)
	check(player.global_position.y > base.y + 1.0, "climbed onto it with jump (y %.2f)" % player.global_position.y)


func test_climbs_out_of_a_pit_dug_in_the_ice() -> void:
	# A closed 1.3 m deep hole in the top layer, away from camp and finds.
	var top: float = terrain.surface_y()
	var lo: Vector3 = Vector3(DIG_AT.x - 0.4, top - 1.3, DIG_AT.y - 0.4)
	var hi: Vector3 = Vector3(DIG_AT.x + 0.4, top + 1.0, DIG_AT.y + 0.4)
	terrain.subtract_shape((lo + hi) * 0.5, (hi - lo).length() * 0.5 + 0.2,
			func(p: Vector3) -> float: return _box_distance(p, lo, hi))
	terrain.rebuild_all_now()
	await wait_frames(5)
	player.teleport_to(terrain.to_global(Vector3(DIG_AT.x, top - 1.25, DIG_AT.y)))
	await wait_frames(40)
	var floor_y: float = player.global_position.y
	var top_y: float = terrain.to_global(Vector3(0.0, top, 0.0)).y
	check(floor_y < top_y - 1.0, "player is at the bottom of a deep hole (%.2f, top %.2f)" % [floor_y, top_y])
	await _hold([InputActions.MOVE_FORWARD], 1.0)
	check(player.global_position.y < top_y - 0.8, "walking alone does not get out")
	_face_plus_x()
	Input.action_press(InputActions.MOVE_FORWARD)
	Input.action_press(InputActions.JUMP)
	var best_y: float = floor_y
	for i: int in 90:  # stop once out
		await wait_frames(2)
		best_y = maxf(best_y, player.global_position.y)
		if player.is_on_ground() and player.global_position.y > top_y - 0.3:
			break
	Input.action_release(InputActions.MOVE_FORWARD)
	Input.action_release(InputActions.JUMP)
	check(best_y > top_y - 0.3, "climbed out of the hole (from %.2f up to %.2f)" % [floor_y, best_y])


func test_get_unstuck_button_moves_player_to_start() -> void:
	var menu: PitMenu = level.get_node("%PitMenu") as PitMenu
	player.teleport_to(Vector3(8.0, 5.0, 8.0))
	menu.open()
	var pressed: bool = false
	for child: Node in menu.find_children("*", "Button", true, false):
		var b: Button = child as Button
		if b.text.begins_with("Get unstuck") and not b.is_queued_for_deletion():
			b.pressed.emit()
			pressed = true
			break
	check(pressed, "Get unstuck button is in the Pit menu")
	check(not menu.is_open(), "menu closes")
	var spawn: Node3D = level.get_node("%SpawnPoint") as Node3D
	check(player.global_position.distance_to(spawn.global_position) < 0.01, "player is back at the start")


## Signed distance to an axis-aligned box (negative inside).
static func _box_distance(p: Vector3, lo: Vector3, hi: Vector3) -> float:
	var c: Vector3 = (lo + hi) * 0.5
	var q: Vector3 = (p - c).abs() - (hi - lo) * 0.5
	return q.max(Vector3.ZERO).length() + minf(maxf(q.x, maxf(q.y, q.z)), 0.0)


func test_walks_down_and_up_steps_dug_into_the_ice() -> void:
	# Avery's plan for deep finds: dig your own steps. Cut a 3.5 m deep
	# staircase (0.35 m rise, 0.5 m run) into the pit and walk it both ways
	# without jumping. The player must never fall through the ice.
	var top: float = terrain.surface_y()
	var rise: float = 0.35
	var run: float = 0.5
	var steps: int = 10
	var x0: float = DIG_AT.x
	var z0: float = DIG_AT.y
	for k: int in steps:  # step k: floor (k + 1) rises below the surface
		var lo: Vector3 = Vector3(x0 + k * run, top - (k + 1) * rise, z0)
		var hi: Vector3 = Vector3(x0 + steps * run + 0.5, top + 1.0, z0 + 1.0)
		terrain.subtract_shape((lo + hi) * 0.5, (hi - lo).length() * 0.5 + 0.2,
				func(p: Vector3) -> float: return _box_distance(p, lo, hi))
	terrain.rebuild_all_now()
	await wait_frames(5)
	var ground_y: float = terrain.to_global(Vector3(0, top, 0)).y
	var bottom_y: float = ground_y - steps * rise
	# Start on the surface before the first step, facing +X (down the stairs).
	player.teleport_to(terrain.to_global(Vector3(x0 - 1.0, top + 0.05, z0 + 0.5)))
	_face_plus_x()
	await wait_frames(10)
	var lowest: float = player.global_position.y
	Input.action_press(InputActions.MOVE_FORWARD)
	for i: int in 300:
		await wait_frames(1)
		lowest = minf(lowest, player.global_position.y)
	Input.action_release(InputActions.MOVE_FORWARD)
	check(player.global_position.y < bottom_y + 0.6, "walked down the steps (at %.2f, bottom %.2f)" % [player.global_position.y, bottom_y])
	player.rotation = Vector3(0.0, PI * 0.5, 0.0)  # face -X, back up
	var highest: float = player.global_position.y
	Input.action_press(InputActions.MOVE_FORWARD)
	for i: int in 300:
		await wait_frames(1)
		lowest = minf(lowest, player.global_position.y)
		highest = maxf(highest, player.global_position.y)
	Input.action_release(InputActions.MOVE_FORWARD)
	await wait_frames(30)
	check(highest > ground_y - 0.3, "walked back up to the surface (%.2f)" % highest)
	check(lowest > bottom_y - 0.3, "never fell through the ice (lowest %.2f)" % lowest)
	check(player.is_on_ground(), "standing on the ground at the end")


## A 4 m ladder-style climb zone (no meta = ladder speed) with a floor below.
func _ladder_zone(base: Vector3) -> void:
	_box(base + Vector3(0.0, -0.5, 0.0), Vector3(6.0, 1.0, 6.0))
	var zone: Area3D = Area3D.new()
	zone.collision_layer = PhysicsLayers.LADDER
	zone.collision_mask = 0
	zone.monitoring = false
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(0.9, 4.0, 0.8)
	shape.shape = box
	zone.add_child(shape)
	level.add_child(zone)
	zone.global_position = base + Vector3(0.0, 2.0, 0.0)


func test_ladder_goes_down_with_back_or_looking_down() -> void:
	# BUGS B-012: going down a ladder was nearly impossible.
	var base: Vector3 = Vector3(-20.0, SKY, -20.0)
	_ladder_zone(base)
	await wait_frames(2)
	_face_plus_x()
	player.teleport_to(base + Vector3(0.0, 2.5, 0.0))
	await wait_frames(3)
	check_near(player.velocity.y, 0.0, 0.1, "hangs on with no input")
	Input.action_press(InputActions.MOVE_BACK)
	await wait_frames(20)
	check(player.velocity.y < -1.0, "S climbs down (vy %.2f)" % player.velocity.y)
	var drift: float = Vector2(player.global_position.x - base.x, player.global_position.z - base.z).length()
	check(drift < 0.2, "S does not walk you off the ladder (%.2f m)" % drift)
	Input.action_release(InputActions.MOVE_BACK)
	player.teleport_to(base + Vector3(0.0, 2.5, 0.0))
	player.head.rotation.x = -1.0  # look down at your feet
	Input.action_press(InputActions.MOVE_FORWARD)
	await wait_frames(20)
	check(player.velocity.y < -1.0, "W while looking down climbs down (vy %.2f)" % player.velocity.y)
	Input.action_release(InputActions.MOVE_FORWARD)
	player.teleport_to(base + Vector3(0.0, 2.5, 0.0))
	player.head.rotation.x = 0.0
	Input.action_press(InputActions.MOVE_FORWARD)
	await wait_frames(10)
	check(player.velocity.y > 1.0, "W looking ahead still climbs up (vy %.2f)" % player.velocity.y)
