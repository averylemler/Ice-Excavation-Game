class_name PlayerController
extends CharacterBody3D
## First-person movement and mouse look. Input is only read on the PC that
## owns this player (its multiplayer authority). Owns the Interactor and
## ToolUser children. Must NOT touch money, ice or packs.

@export var config: PlayerConfig

## False while a menu, the shop or the console is open.
var input_enabled: bool = true
## Debug cheat: fly through everything.
var noclip: bool = false

@onready var head: Node3D = %Head
@onready var camera: Camera3D = %Camera
@onready var interactor: Interactor = %Interactor
@onready var tool_user: ToolUser = %ToolUser
@onready var body_mesh: MeshInstance3D = %Body


func _ready() -> void:
	var mine: bool = is_multiplayer_authority()
	camera.current = mine
	body_mesh.visible = not mine  # don't see the inside of your own body
	set_physics_process(mine)
	set_process_unhandled_input(mine)
	interactor.set_reach(config.interact_reach)
	interactor.set_active(mine)
	tool_user.set_active(mine)
	collision_layer = PhysicsLayers.PLAYER
	collision_mask = PhysicsLayers.WORLD | PhysicsLayers.ICE | PhysicsLayers.SPECIMEN
	if mine:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


## Turns player input on/off (menus call this through the level).
func set_input_enabled(enabled: bool) -> void:
	input_enabled = enabled
	interactor.set_active(enabled and is_multiplayer_authority())
	tool_user.set_active(enabled and is_multiplayer_authority())
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if enabled else Input.MOUSE_MODE_VISIBLE


## Lines for the debug overlay's player panel.
func debug_lines() -> PackedStringArray:
	return PackedStringArray([
		"pos %s  vel %.2f m/s" % [global_position.snapped(Vector3.ONE * 0.01), velocity.length()],
		"on floor %s  authority %d  noclip %s" % [is_on_floor(), get_multiplayer_authority(), noclip],
	])


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(InputActions.TOGGLE_MOUSE) and input_enabled:
		var captured: bool = Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if captured else Input.MOUSE_MODE_CAPTURED
	var motion: InputEventMouseMotion = event as InputEventMouseMotion
	if motion != null and input_enabled and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		rotate_y(-motion.relative.x * config.mouse_sensitivity)
		head.rotation.x = clampf(head.rotation.x - motion.relative.y * config.mouse_sensitivity, -1.5, 1.5)
	var click: InputEventMouseButton = event as InputEventMouseButton
	if click != null and click.pressed and input_enabled and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _physics_process(delta: float) -> void:
	var wish: Vector2 = Vector2.ZERO
	if input_enabled:
		wish = Input.get_vector(InputActions.MOVE_LEFT, InputActions.MOVE_RIGHT,
				InputActions.MOVE_FORWARD, InputActions.MOVE_BACK)
	var speed: float = config.sprint_speed if input_enabled and Input.is_action_pressed(InputActions.SPRINT) else config.walk_speed
	if noclip:
		var fly: Vector3 = (camera.global_basis * Vector3(wish.x, 0.0, wish.y)) * speed * 2.0
		global_position += fly * delta
		velocity = Vector3.ZERO
		return
	var dir: Vector3 = (global_basis * Vector3(wish.x, 0.0, wish.y)).normalized()
	var target: Vector3 = dir * speed
	velocity.x = move_toward(velocity.x, target.x, config.acceleration * delta)
	velocity.z = move_toward(velocity.z, target.z, config.acceleration * delta)
	if is_on_floor():
		if input_enabled and Input.is_action_just_pressed(InputActions.JUMP):
			velocity.y = config.jump_velocity
	else:
		velocity.y -= config.gravity * delta
	move_and_slide()
