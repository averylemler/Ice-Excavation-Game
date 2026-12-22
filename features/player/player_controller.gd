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
## Falls are capped at this speed (m/s). The level sets it while the player is
## in the pit's chamber, so the long drop to its floor is gentle. INF = no cap.
var fall_speed_limit: float = INF
## Walking speed multiplier (1 = normal). The level's ColdMeter lowers it
## while the player is freezing deep in the pit.
var speed_scale: float = 1.0
## True while falling ice holds the player down (cave-in): they can look
## around but not walk, jump or climb. teleport_to() frees them.
var pinned: bool = false
## Id of the tool in this player's hands. Set by the owning PC, synced to the
## others (player.tscn Sync) so friends see which tool you hold.
var held_tool: StringName = &"":
	set = _set_held_tool
## True while crouched (hold Ctrl). Set by the owning PC, synced to the others
## (player.tscn Sync) so the body shrinks for everyone.
var crouching: bool = false:
	set = _set_crouching

# Ledge climb in progress (see LedgeClimber): straight up, then forward.
var _climb_from: Vector3 = Vector3.ZERO
var _climb_to: Vector3 = Vector3.ZERO
var _climb_left: float = 0.0
var _climb_time: float = 0.0
# Seconds until the next ledge search is allowed (BUGS B-006).
var _climb_check_wait: float = 0.0
var _ladder_probe: PhysicsShapeQueryParameters3D = null
var _on_ladder: bool = false
var _on_ground: bool = false
var _ice_mover: IceMover = IceMover.new()  # moves the body where ice is close (BUGS B-052)

@onready var head: Node3D = %Head
@onready var camera: Camera3D = %Camera
@onready var interactor: Interactor = %Interactor
@onready var tool_user: ToolUser = %ToolUser
@onready var body_mesh: MeshInstance3D = %Body
@onready var _collision: CollisionShape3D = $Collision


func _ready() -> void:
	var mine: bool = is_multiplayer_authority()
	# Own copies: the scene's shape and mesh are shared by every player.
	_collision.shape = _collision.shape.duplicate()
	body_mesh.mesh = body_mesh.mesh.duplicate()
	_apply_body_height()
	_ice_mover.setup(self, _collision, config)
	camera.current = mine
	body_mesh.visible = not mine  # don't see the inside of your own body
	if not mine:
		_add_name_tag()
	set_physics_process(mine)
	set_process_unhandled_input(mine)
	interactor.set_reach(config.interact_reach)
	interactor.set_active(mine)
	tool_user.set_active(mine)
	tool_user.equipped.connect(func(t: ToolDefinition) -> void:
		if is_multiplayer_authority():
			held_tool = t.id)
	if mine and tool_user.tool != null:
		held_tool = tool_user.tool.id
	elif not mine and held_tool != &"":
		tool_user.equip(held_tool)  # value arrived before _ready
	collision_layer = PhysicsLayers.PLAYER
	collision_mask = PhysicsLayers.WORLD | PhysicsLayers.ICE_WALK | PhysicsLayers.SPECIMEN  # coarse ice (B-006)
	if mine:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


## Turns player input on/off (menus call this through the level).
func set_input_enabled(enabled: bool) -> void:
	input_enabled = enabled
	interactor.set_active(enabled and is_multiplayer_authority())
	tool_user.set_active(enabled and is_multiplayer_authority())
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if enabled else Input.MOUSE_MODE_VISIBLE


func _set_held_tool(id: StringName) -> void:
	held_tool = id
	if tool_user != null and not is_multiplayer_authority() and id != &"" \
			and (tool_user.tool == null or tool_user.tool.id != id):
		tool_user.equip(id)  # show a friend's tool


## Puts the player at `pos`, standing still (Get unstuck button, cheats).
func teleport_to(pos: Vector3) -> void:
	global_position = pos
	velocity = Vector3.ZERO
	_climb_left = 0.0
	pinned = false


## True while climbing a ledge or step.
func is_climbing() -> bool:
	return _climb_left > 0.0


## True while standing on something. Use this, not is_on_floor(): that one
## only knows about moves made by move_and_slide() (see _move()).
func is_on_ground() -> bool:
	return _on_ground


## Lines for the debug overlay's player panel.
func debug_lines() -> PackedStringArray:
	return PackedStringArray([
		"pos %s  vel %.2f m/s" % [global_position.snapped(Vector3.ONE * 0.01), velocity.length()],
		"on floor %s  climbing %s  on ladder %s  crouching %s  authority %d  noclip %s" % [_on_ground,
			is_climbing(), _on_ladder, crouching, get_multiplayer_authority(), noclip],
		"last move near ice: %.2f ms, %d checks" % [_ice_mover.last_ms, _ice_mover.checks],
	])


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(InputActions.TOGGLE_MOUSE) and input_enabled:
		var captured: bool = Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if captured else Input.MOUSE_MODE_CAPTURED
	var motion: InputEventMouseMotion = event as InputEventMouseMotion
	if motion != null and input_enabled and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var look: float = config.mouse_sensitivity * GameSettings.current().sensitivity
		rotate_y(-motion.relative.x * look)
		head.rotation.x = clampf(head.rotation.x - motion.relative.y * look, -1.5, 1.5)
	var click: InputEventMouseButton = event as InputEventMouseButton
	if click != null and click.pressed and input_enabled and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _physics_process(delta: float) -> void:
	if pinned:
		return
	var wish: Vector2 = Vector2.ZERO
	if input_enabled:
		wish = Input.get_vector(InputActions.MOVE_LEFT, InputActions.MOVE_RIGHT,
				InputActions.MOVE_FORWARD, InputActions.MOVE_BACK)
	_update_crouch(delta)
	var speed: float = config.sprint_speed if input_enabled and Input.is_action_pressed(InputActions.SPRINT) else config.walk_speed
	if crouching:
		speed = config.crouch_speed
	speed *= speed_scale
	if noclip:
		var fly: Vector3 = (camera.global_basis * Vector3(wish.x, 0.0, wish.y)) * speed * 2.0
		global_position += fly * delta
		velocity = Vector3.ZERO
		return
	if _climb_left > 0.0:
		_step_climb(delta)
		return
	var jump_held: bool = input_enabled and Input.is_action_pressed(InputActions.JUMP)
	var climb_speed: float = _ladder_speed()
	_on_ladder = climb_speed > 0.0
	var climb: float = _ladder_climb(wish, jump_held) if _on_ladder else 0.0
	if _on_ladder and climb < 0.0 and not _on_ground:
		wish.y = 0.0  # going down: don't drift off the ladder (BUGS B-012)
	var dir: Vector3 = (global_basis * Vector3(wish.x, 0.0, wish.y)).normalized()
	var target: Vector3 = dir * speed
	velocity.x = move_toward(velocity.x, target.x, config.acceleration * delta)
	velocity.z = move_toward(velocity.z, target.z, config.acceleration * delta)
	if _on_ladder:
		velocity.y = climb * climb_speed
	elif _on_ground:
		if input_enabled and Input.is_action_just_pressed(InputActions.JUMP):
			velocity.y = config.jump_velocity
	else:
		velocity.y = maxf(velocity.y - config.gravity * delta, -fall_speed_limit)
	var blocked: bool = _move(delta)
	_climb_check_wait = maxf(0.0, _climb_check_wait - delta)
	if dir != Vector3.ZERO and blocked and _climb_check_wait <= 0.0:
		_try_climb(dir, jump_held)


# Moves the body at `velocity` for one tick. Returns true if a wall is in the way.
func _move(delta: float) -> bool:
	if _ice_mover.is_near_ice(velocity * delta):
		_ice_mover.move(velocity, delta, _on_ground)
		velocity = _ice_mover.velocity
		_on_ground = _ice_mover.on_floor
		return _ice_mover.on_wall
	move_and_slide()
	_on_ground = is_on_floor()
	return is_on_wall()


## -1 down, 1 up, 0 hang on, while on a ladder or rope. W climbs toward where
## you look (looking down = down), S or Ctrl always climbs down, Space up.
func _ladder_climb(wish: Vector2, jump_held: bool) -> float:
	if input_enabled and Input.is_action_pressed(InputActions.CROUCH):
		return -1.0
	if wish.y > 0.0:
		return -1.0
	if wish.y < 0.0:
		return -1.0 if head.rotation.x < -config.ladder_look_down else 1.0
	return 1.0 if jump_held else 0.0


## Climb speed of the ladder or rope zone the player overlaps, 0 if none.
## A zone may carry its own speed in meta "climb_speed" (rappel ropes).
func _ladder_speed() -> float:
	if _ladder_probe == null:
		var sphere: SphereShape3D = SphereShape3D.new()
		sphere.radius = 0.35
		_ladder_probe = PhysicsShapeQueryParameters3D.new()
		_ladder_probe.shape = sphere
		_ladder_probe.collision_mask = PhysicsLayers.LADDER
		_ladder_probe.collide_with_areas = true
		_ladder_probe.collide_with_bodies = false
	_ladder_probe.transform = Transform3D(Basis.IDENTITY, global_position + Vector3.UP * 0.9)
	var hits: Array[Dictionary] = get_world_3d().direct_space_state.intersect_shape(_ladder_probe, 4)
	var best: float = 0.0
	for hit: Dictionary in hits:
		var zone: Object = hit["collider"]
		var speed: float = config.ladder_climb_speed
		if zone != null and zone.has_meta(&"climb_speed"):
			speed = zone.get_meta(&"climb_speed")
		best = maxf(best, speed)
	return best * GameSession.stat(StatIds.CLIMB_SPEED, 1.0)


## Blocked by a wall while moving: walk up a low step, or climb a ledge while
## jump is held (on the ground or mid-jump). See BUGS B-005.
func _try_climb(dir: Vector3, jump_held: bool) -> void:
	var max_h: float = config.mantle_height if jump_held else (config.step_height if _on_ground else 0.0)
	if max_h <= 0.0:
		return
	var to: Vector3 = LedgeClimber.find_climb(self, _collision, dir, max_h, not jump_held)
	if to == global_position:
		_climb_check_wait = config.climb_check_interval  # don't search every tick
		return
	_climb_from = global_position
	_climb_to = to
	_climb_time = LedgeClimber.climb_duration(to.y - global_position.y, config.mantle_height, config.mantle_time)
	_climb_left = _climb_time
	velocity = Vector3.ZERO


func _step_climb(delta: float) -> void:
	_climb_left = maxf(0.0, _climb_left - delta)
	var t: float = 1.0 - _climb_left / _climb_time
	var up: float = clampf(t / 0.55, 0.0, 1.0)  # rise first, then move onto the ledge,
	var fwd: float = clampf((t - 0.55) / 0.45, 0.0, 1.0)  # the path find_climb checked
	var flat: Vector3 = Vector3(_climb_to.x - _climb_from.x, 0.0, _climb_to.z - _climb_from.z)
	global_position = _climb_from + Vector3.UP * (_climb_to.y - _climb_from.y) * up + flat * fwd


# Owning PC: crouch while Ctrl is held; stand up only where there is room.
# The eyes glide to their new height.
func _update_crouch(delta: float) -> void:
	var want: bool = input_enabled and Input.is_action_pressed(InputActions.CROUCH) and not noclip
	if want != crouching and (want or _room_to_stand()):
		crouching = want
	var eye: float = config.crouch_eye_height if crouching else config.stand_eye_height
	head.position.y = move_toward(head.position.y, eye, config.crouch_eye_speed * delta)


# True if nothing solid is in the way of standing up.
func _room_to_stand() -> bool:
	var probe: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	var capsule: CapsuleShape3D = CapsuleShape3D.new()
	capsule.radius = (_collision.shape as CapsuleShape3D).radius * 0.9
	capsule.height = config.stand_height
	probe.shape = capsule
	probe.transform = Transform3D(Basis.IDENTITY, global_position + Vector3.UP * (config.stand_height * 0.5 + 0.02))
	probe.collision_mask = collision_mask
	probe.exclude = [get_rid()]
	return get_world_3d().direct_space_state.intersect_shape(probe, 1).is_empty()


# A floating name over a friend's body, so you can find each other.
func _add_name_tag() -> void:
	var tag: Label3D = Label3D.new()
	tag.name = "NameTag"
	tag.text = "Host" if get_multiplayer_authority() == Net.HOST_PEER_ID else "Friend"
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.no_depth_test = true
	tag.font_size = 48
	tag.pixel_size = 0.004
	UiStyle.sign_text(tag, true, UiStyle.config().green)
	tag.position = Vector3.UP * (config.stand_height + 0.35)
	add_child(tag)


func _set_crouching(value: bool) -> void:
	crouching = value
	if is_node_ready():
		_apply_body_height()


# Every PC: the capsule and the body mesh match crouching (feet stay put).
func _apply_body_height() -> void:
	var h: float = config.crouch_height if crouching else config.stand_height
	(_collision.shape as CapsuleShape3D).height = h
	_collision.position.y = h * 0.5
	(body_mesh.mesh as CapsuleMesh).height = h
	body_mesh.position.y = h * 0.5
	if not is_multiplayer_authority():
		head.position.y = config.crouch_eye_height if crouching else config.stand_eye_height
