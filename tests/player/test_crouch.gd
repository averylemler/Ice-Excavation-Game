extends TestCase
## Crouch (hold Ctrl): lower eyes, shorter body, slower walk, and no standing
## up into a low ceiling.

var level: Node3D = null
var player: PlayerController = null
const SKY: float = 40.0


func before_each() -> void:
	SaveService.save_dir = "user://test_saves"
	SaveService.delete_save()
	level = (load("res://levels/pit_site.tscn") as PackedScene).instantiate() as Node3D
	tree.root.add_child(level)
	await wait_frames(3)
	player = level.find_child("1", true, false) as PlayerController
	await wait_for_loading_screen(level)
	_box(Vector3(0.0, SKY - 0.5, 0.0), Vector3(8.0, 1.0, 8.0))  # a floor in the sky
	player.teleport_to(Vector3(0.0, SKY + 0.05, 0.0))
	await wait_frames(10)


func after_each() -> void:
	Input.action_release(InputActions.CROUCH)
	Input.action_release(InputActions.MOVE_FORWARD)
	SaveService.delete_save()
	level.queue_free()
	await wait_frames(2)


func _box(center: Vector3, size: Vector3) -> StaticBody3D:
	var body: StaticBody3D = StaticBody3D.new()
	body.collision_layer = PhysicsLayers.WORLD
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	level.add_child(body)
	body.global_position = center
	return body


func test_crouch_lowers_eyes_and_slows_walking() -> void:
	var stand_eye: float = player.head.global_position.y
	Input.action_press(InputActions.CROUCH)
	await wait_frames(30)
	check(player.crouching, "crouching while Ctrl is held")
	check(player.head.global_position.y < stand_eye - 0.6, "eyes lower (%.2f -> %.2f)" % [stand_eye, player.head.global_position.y])
	var start: Vector3 = player.global_position
	Input.action_press(InputActions.MOVE_FORWARD)
	await wait_frames(30)
	var speed: float = Vector2(player.velocity.x, player.velocity.z).length()
	Input.action_release(InputActions.MOVE_FORWARD)
	check(player.global_position.distance_to(start) > 0.1, "still walks while crouched")
	check_near(speed, player.config.crouch_speed, 0.1, "crouched walk speed")
	Input.action_release(InputActions.CROUCH)
	await wait_frames(30)
	check(not player.crouching, "stands up when Ctrl is let go")
	check(absf(player.head.global_position.y - stand_eye) < 0.05, "eyes back up")


func test_cannot_stand_up_under_a_low_ceiling() -> void:
	Input.action_press(InputActions.CROUCH)
	await wait_frames(20)
	var ceiling: StaticBody3D = _box(Vector3(0.0, SKY + 1.35, 0.0), Vector3(3.0, 0.4, 3.0))  # 1.15 m of room
	await wait_frames(2)
	Input.action_release(InputActions.CROUCH)
	await wait_frames(20)
	check(player.crouching, "stays crouched under a 1.15 m ceiling")
	ceiling.queue_free()
	await wait_frames(5)
	check(not player.crouching, "stands once there is room")
