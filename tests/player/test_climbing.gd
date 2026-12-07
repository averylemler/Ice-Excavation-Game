extends TestCase
## The player can walk up carved steps and climb out of a pit they dug
## (BUGS B-005: Avery got trapped in a pit next to the penguins).

var level: Node3D = null
var player: PlayerController = null


func before_each() -> void:
	SaveService.save_dir = "user://test_saves"
	SaveService.delete_save()
	level = (load("res://levels/dig_site.tscn") as PackedScene).instantiate() as Node3D
	tree.root.add_child(level)
	await wait_frames(3)
	player = _find_player(level)


func after_each() -> void:
	for action: StringName in [InputActions.MOVE_FORWARD, InputActions.JUMP]:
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
	var base: Vector3 = Vector3(20.0, 0.0, 20.0)
	_box(base + Vector3(0.0, -0.5, 0.0), Vector3(6.0, 1.0, 6.0))      # floor
	_box(base + Vector3(2.0, 0.2, 0.0), Vector3(2.0, 0.4, 6.0))       # 0.4 m step
	await wait_frames(2)
	player.teleport_to(base + Vector3(-1.0, 0.1, 0.0))
	_face_plus_x()
	await _hold([InputActions.MOVE_FORWARD], 1.5)
	check(player.global_position.y > base.y + 0.3, "stood on the step (y %.2f)" % player.global_position.y)


func test_climbs_out_of_a_deep_box_pit_with_jump() -> void:
	var base: Vector3 = Vector3(-20.0, 0.0, 20.0)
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
	# A closed 1.3 m deep pit in a 3 m block, away from the find.
	GameSession.progression.host_unlock_all()
	GameSession.progression.request_start_level(GameSession.progression.index_of(&"crashed_satellite"))
	await wait_frames(5)
	var block: IceBlock = GameSession.ice.block as IceBlock
	var top: float = block.volume.block_size.y
	for x: float in [0.7, 0.9]:
		for z: float in [0.7, 0.9]:
			var y: float = top
			while y > top - 1.1:
				GameSession.ice.host_carve_exact(CarveOp.create(Vector3(x, y, z), 0.32, 0.0, 1, 0.0, 0.0))
				y -= 0.1
	await wait_frames(90)  # meshes and collision rebuild on worker threads
	player.teleport_to(block.to_global(Vector3(0.8, top - 1.3, 0.8)))
	await wait_frames(40)
	var floor_y: float = player.global_position.y
	var top_y: float = block.to_global(Vector3(0.0, top, 0.0)).y
	check(floor_y < top_y - 1.0, "player is at the bottom of a deep pit (%.2f, top %.2f)" % [floor_y, top_y])
	await _hold([InputActions.MOVE_FORWARD], 1.0)
	check(player.global_position.y < top_y - 0.8, "walking alone does not get out")
	_face_plus_x()
	Input.action_press(InputActions.MOVE_FORWARD)
	Input.action_press(InputActions.JUMP)
	var best_y: float = floor_y
	for i: int in 90:  # stop once out, before walking off the far edge
		await wait_frames(2)
		best_y = maxf(best_y, player.global_position.y)
		if player.is_on_floor() and player.global_position.y > top_y - 0.3:
			break
	Input.action_release(InputActions.MOVE_FORWARD)
	Input.action_release(InputActions.JUMP)
	check(best_y > top_y - 0.3, "climbed out of the pit (from %.2f up to %.2f)" % [floor_y, best_y])


func test_get_unstuck_button_moves_player_to_start() -> void:
	var menu: DigMenu = level.get_node("%DigMenu") as DigMenu
	player.teleport_to(Vector3(30.0, 5.0, 30.0))
	menu.open()
	var pressed: bool = false
	for child: Node in menu.find_children("*", "Button", true, false):
		var b: Button = child as Button
		if b.text.begins_with("Get unstuck") and not b.is_queued_for_deletion():
			b.pressed.emit()
			pressed = true
			break
	check(pressed, "Get unstuck button is in the Dig menu")
	check(not menu.is_open(), "menu closes")
	var spawn: Node3D = level.get_node("%SpawnPoint") as Node3D
	check(player.global_position.distance_to(spawn.global_position) < 0.01, "player is back at the start")


## Signed distance to an axis-aligned box (negative inside).
static func _box_distance(p: Vector3, lo: Vector3, hi: Vector3) -> float:
	var c: Vector3 = (lo + hi) * 0.5
	var q: Vector3 = (p - c).abs() - (hi - lo) * 0.5
	return q.max(Vector3.ZERO).length() + minf(maxf(q.x, maxf(q.y, q.z)), 0.0)


func test_walks_up_and_down_steps_dug_into_the_mammoth_block() -> void:
	# Avery's mammoth plan: dig your own steps up the 3.6 m block. Cut a
	# staircase (0.35 m rise, 0.5 m run) into one side and walk it both ways
	# without jumping. The player must never fall through the ice.
	GameSession.progression.host_unlock_all()
	GameSession.progression.request_start_level(GameSession.progression.index_of(&"woolly_mammoth"))
	await wait_frames(5)
	var block: IceBlock = GameSession.ice.block as IceBlock
	var size: Vector3 = block.volume.block_size
	var rise: float = 0.35
	var run: float = 0.5
	var z0: float = 0.0
	var z1: float = 1.0
	var steps: int = ceili(size.y / rise)
	for k: int in steps:
		var lo: Vector3 = Vector3(k * run, (k + 1) * rise, z0 - 0.5)
		var hi: Vector3 = Vector3((k + 1) * run + 0.01, size.y + 1.0, z1)
		block.subtract_shape((lo + hi) * 0.5, (hi - lo).length() * 0.5 + 0.2,
				func(p: Vector3) -> float: return _box_distance(p, lo, hi))
	block.rebuild_all_now()
	await wait_frames(5)
	var ground_y: float = block.to_global(Vector3.ZERO).y
	var top_y: float = block.to_global(Vector3(0, size.y, 0)).y
	# Start outside the block on the -X side, in line with the stairs.
	player.teleport_to(block.to_global(Vector3(-1.0, 0.05, (z0 + z1) * 0.5)))
	player.rotation = Vector3(0.0, -PI * 0.5, 0.0)  # face +X, up the stairs
	await wait_frames(10)
	var lowest: float = player.global_position.y
	var highest: float = lowest
	Input.action_press(InputActions.MOVE_FORWARD)
	for i: int in 300:
		await wait_frames(1)
		lowest = minf(lowest, player.global_position.y)
		highest = maxf(highest, player.global_position.y)
	Input.action_release(InputActions.MOVE_FORWARD)
	check(highest > top_y - 0.6, "walked up the steps (reached %.2f, top %.2f)" % [highest, top_y])
	player.rotation = Vector3(0.0, PI * 0.5, 0.0)  # face -X, back down
	Input.action_press(InputActions.MOVE_FORWARD)
	for i: int in 300:
		await wait_frames(1)
		lowest = minf(lowest, player.global_position.y)
	Input.action_release(InputActions.MOVE_FORWARD)
	await wait_frames(30)
	check(player.global_position.y < ground_y + 0.5, "walked back down to the ground (%.2f)" % player.global_position.y)
	check(lowest > ground_y - 0.3, "never fell through the ice or the ground (lowest %.2f)" % lowest)
	check(player.is_on_floor(), "standing on the ground at the end")
