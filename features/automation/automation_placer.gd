class_name AutomationPlacer
extends Node3D
## The local player's automation keys: G puts an Ice Robot on the ice you
## look at (or picks up the robot you look at), V stands the Hopper on the
## snow you look at, N lays a conveyor belt (press at the start, then at the
## end; a see-through belt shows it meanwhile; N on the start spot
## cancels), M stands the Block Compactor.
## Added to the local player by the level. Only calls request_*.
## Must NOT change game state.

## Emitted with a hint for the HUD (e.g. "Belt started").
signal message(text: String)

const GHOST_COLOR: Color = Color(0.4, 0.9, 1.0, 0.35)

var _robots: RobotService = null
var _hopper: HopperService = null
var _conveyor: ConveyorService = null
var _player: PlayerController = null
var _belt_start: Vector3 = Vector3.INF
var _ghost: MeshInstance3D = MeshInstance3D.new()


## Connects to the services and the player it acts for.
func bind(robots: RobotService, hopper: HopperService, conveyor: ConveyorService, player: PlayerController) -> void:
	_robots = robots
	_hopper = hopper
	_conveyor = conveyor
	_player = player
	var mesh: BoxMesh = BoxMesh.new()
	mesh.size = Vector3(AutomationModels.BELT_WIDTH, 0.1, 1.0)
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_color = GHOST_COLOR
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mesh.material = material
	_ghost.mesh = mesh
	_ghost.top_level = true
	_ghost.visible = false
	add_child(_ghost)


## True while a belt's start is set and its end is not.
func is_laying_belt() -> bool:
	return _belt_start != Vector3.INF


## Where the player looks (world) and what is there: {"pos", "collider"}, or
## empty if nothing is within reach.
func aim() -> Dictionary:
	var camera: Camera3D = _player.camera
	var from: Vector3 = camera.global_position
	var to: Vector3 = from - camera.global_basis.z * _robots.config.place_reach
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from, to,
			PhysicsLayers.WORLD | PhysicsLayers.ICE | PhysicsLayers.ICE_WALK | PhysicsLayers.INTERACTABLE)
	query.exclude = [_player.get_rid()]
	query.collide_with_areas = false
	var hit: Dictionary = _player.get_world_3d().direct_space_state.intersect_ray(query)
	return {} if hit.is_empty() else {"pos": hit["position"], "collider": hit["collider"]}


## G: picks up the robot in view, or puts one on the ice in view.
func place_robot() -> void:
	var hit: Dictionary = aim()
	if hit.is_empty():
		message.emit("Look at the ice where the robot should dig.")
		return
	var collider: Object = hit["collider"]
	if collider is Node and (collider as Node).has_meta(&"robot_index"):
		var index: int = (collider as Node).get_meta(&"robot_index")
		_robots.request_pick_up(index)
	else:
		var at: Vector3 = hit["pos"]
		_robots.request_place(at)


## V / M: stands the hopper or the Block Compactor on the snow in view.
func place_yard_machine(compactor: bool) -> void:
	var hit: Dictionary = aim()
	if hit.is_empty():
		message.emit("Look at the snow beside the pit.")
		return
	var facing: float = _player.global_rotation.y
	var at: Vector3 = hit["pos"]
	if compactor:
		_conveyor.request_place_compactor(at, facing)
	else:
		_hopper.request_place(at, facing)


## N: first press sets the belt's start, the second lays it. Pressing N
## while looking at a belt picks that belt up.
func place_belt() -> void:
	var hit: Dictionary = aim()
	if hit.is_empty():
		message.emit("Look at the snow beside the pit.")
		return
	var collider: Object = hit["collider"]
	if not is_laying_belt() and collider is Node and (collider as Node).has_meta(&"belt_index"):
		var index: int = (collider as Node).get_meta(&"belt_index")
		_conveyor.request_remove_belt(index)
		return
	var aimed: Vector3 = hit["pos"]
	var at: Vector3 = AutomationLine.snap(aimed, _conveyor.belts, _conveyor.config.snap_distance)
	if not is_laying_belt():
		_belt_start = at
		message.emit("Belt started. Look where it should end and press N again (N on the same spot cancels).")
		return
	if Vector2(at.x - _belt_start.x, at.z - _belt_start.z).length() < _conveyor.config.belt_min_length:
		message.emit("Belt cancelled.")
	else:
		_conveyor.request_place_belt(_belt_start, at)
	_belt_start = Vector3.INF
	_ghost.visible = false


func _process(_delta: float) -> void:
	if not is_laying_belt() or _player == null:
		return
	var hit: Dictionary = aim()
	if hit.is_empty():
		_ghost.visible = false
		return
	var aimed: Vector3 = hit["pos"]
	var end: Vector3 = AutomationLine.snap(aimed, _conveyor.belts, _conveyor.config.snap_distance)
	var flat: Vector3 = Vector3(end.x - _belt_start.x, 0.0, end.z - _belt_start.z)
	_ghost.visible = flat.length() > 0.05
	if _ghost.visible:
		var mid: Vector3 = (_belt_start + end) * 0.5 + Vector3.UP * AutomationModels.BELT_HEIGHT
		_ghost.global_transform = Transform3D(Basis.looking_at(flat.normalized(), Vector3.UP), mid)
		_ghost.scale = Vector3(1.0, 1.0, flat.length())


func _unhandled_input(event: InputEvent) -> void:
	if _player == null or not _player.input_enabled or Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		return
	if event.is_action_pressed(InputActions.PLACE_ROBOT):
		place_robot()
	elif event.is_action_pressed(InputActions.PLACE_HOPPER):
		place_yard_machine(false)
	elif event.is_action_pressed(InputActions.PLACE_BELT):
		place_belt()
	elif event.is_action_pressed(InputActions.PLACE_BLOCK_COMPACTOR):
		place_yard_machine(true)
	else:
		return
	get_viewport().set_input_as_handled()
