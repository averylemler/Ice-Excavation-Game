class_name AutomationPlacer
extends Node3D
## The local player's building keys for automation (Avery's build flow). G
## puts an Ice Robot on the ice you look at (or picks it up). Picking a
## Hopper, Block Compactor or Trading Chute (B menu, or V / M) shows a
## see-through outline where you look: left-click places its paid
## blueprint, the mouse wheel turns it, Esc or right-click stops. Picking a
## conveyor belt: click the machine it starts from (or the ground), then
## click the ground for each bend, and click a machine to end it there (or
## press E to stop). Each run is a paid belt blueprint, with arrows the way
## the ice will ride. X on a blueprint cancels it; X on a belt takes it down.
## Added to the local player by the level. Only calls request_*.
## Must NOT change game state.

## Emitted with a hint for the HUD.
signal message(text: String)
## Emitted when placing starts or stops (the level holds the tools meanwhile).
signal placing_changed(active: bool)

## Machines that build from a blueprint (BlueprintService kinds).
const MACHINE_KINDS: Array[StringName] = [&"hopper", &"compactor", &"chute"]
const BELT: StringName = &"belt"
## A belt starts or ends this far (m) from a machine's centre, by kind.
const PORTS: Dictionary[String, float] = {"h": 1.35, "c": 1.0, "t": 1.0, "shop": 1.4}
const TURN_STEP: float = PI / 12.0

var _robots: RobotService = null
var _conveyor: ConveyorService = null
var _blueprints: BlueprintService = null
var _player: PlayerController = null
var _mode: StringName = &""
var _yaw: float = 0.0
## Belt mode: where the next belt starts (INF: not started), and the machine it started on.
var _belt_from: Vector3 = Vector3.INF
var _from_machine: String = ""
var _preview: AutomationPreview = AutomationPreview.new()


## Connects to the services and the player it acts for.
func bind(robots: RobotService, conveyor: ConveyorService, blueprints: BlueprintService, player: PlayerController) -> void:
	_robots = robots
	_conveyor = conveyor
	_blueprints = blueprints
	_player = player
	_preview.name = "Preview"
	add_child(_preview)
	_preview.setup(conveyor.config.belt_speed)


## The kind being placed (&"hopper", &"belt", ...) or &"" (not placing).
func mode() -> StringName:
	return _mode


## True while a belt's start is set and its end is not.
func is_laying_belt() -> bool:
	return _mode == BELT and _belt_from != Vector3.INF


## What the HUD shows while placing ("" when not placing).
func hint() -> String:
	if _mode == BELT:
		return "Click the machine the belt starts from (or the ground)" if _belt_from == Vector3.INF \
				else "Click the ground for a bend, click a machine to end the belt there. E: done. Esc: stop"
	if _mode != &"":
		return "Left-click: place the %s blueprint (%s)   Wheel: turn   Esc: stop" % [
			_blueprints.kind(_mode).title, Format.money(_blueprints.price_of(_mode))]
	return ""


## Starts placing `kind` (&"hopper", &"compactor", &"chute" or &"belt").
func start(kind: StringName) -> void:
	var why: String = _blueprints.kind_refusal(kind)
	if why != "":
		message.emit(why)
		return
	_mode = kind
	_belt_from = Vector3.INF
	_from_machine = ""
	_yaw = _player.global_rotation.y
	placing_changed.emit(true)
	message.emit(hint())


## Stops placing.
func stop() -> void:
	if _mode == &"":
		return
	_mode = &""
	_belt_from = Vector3.INF
	_preview.hide_all()
	placing_changed.emit(false)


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


## Left-click while placing: places the machine blueprint, or the next belt run.
func click() -> void:
	var hit: Dictionary = aim()
	if hit.is_empty():
		message.emit("Look at the snow beside the pit.")
		return
	var aimed: Vector3 = hit["pos"]
	if _mode != BELT:
		_blueprints.request_place(_mode, aimed, aimed, _yaw)
		return
	var target: Object = hit["collider"]
	var machine: String = _machine_of(target)
	if _belt_from == Vector3.INF:
		_belt_from = _belt_point(hit, machine, Vector3.INF)
		_from_machine = machine
		message.emit(hint())
		return
	var end: Vector3 = _belt_point(hit, machine, _belt_from)
	_lay(_start_toward(end), end)
	_belt_from = end
	_from_machine = ""
	if machine != "":
		message.emit("Belt ends at the machine. Fill each belt blueprint with ice (E) to build it.")
		stop()


## E while laying a belt: stops at the last bend.
func finish_belt() -> void:
	message.emit("Belt done. Fill each belt blueprint with ice (E) to build it." if _belt_from != Vector3.INF else "")
	stop()


## X: cancels the blueprint in view, or takes down the belt in view.
func cancel_in_view() -> void:
	var hit: Dictionary = aim()
	var collider: Object = hit.get("collider")
	if collider is Node and (collider as Node).has_meta(&"blueprint_id"):
		var id: int = (collider as Node).get_meta(&"blueprint_id")
		_blueprints.request_cancel(id)
	elif collider is Node and (collider as Node).has_meta(&"belt_index"):
		var index: int = (collider as Node).get_meta(&"belt_index")
		_conveyor.request_remove_belt(index)
		message.emit("Belt taken down.")


## The preview (tests, debug).
func preview() -> AutomationPreview:
	return _preview


func _process(_delta: float) -> void:
	if _mode == &"" or _player == null:
		return
	if not _player.input_enabled:
		stop()  # a menu opened
		return
	var hit: Dictionary = aim()
	if hit.is_empty():
		_preview.hide_all()
		return
	var at: Vector3 = hit["pos"]
	if _mode != BELT:
		_preview.show_machine(_mode, at, _yaw, _blueprints.refusal(_mode, at, at) == "")
		return
	var target: Object = hit["collider"]
	var machine: String = _machine_of(target)
	var end: Vector3 = _belt_point(hit, machine, _belt_from)
	if _belt_from == Vector3.INF:
		_preview.show_start(end)
		return
	var start: Vector3 = _start_toward(end)
	_preview.show_belt(start, end, _run_ok(start, end))


func _input(event: InputEvent) -> void:
	if _mode == &"" or _player == null or Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		return
	var mouse: InputEventMouseButton = event as InputEventMouseButton
	if mouse != null and mouse.pressed:
		match mouse.button_index:
			MOUSE_BUTTON_LEFT:
				click()
			MOUSE_BUTTON_RIGHT:
				stop()
			MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN:
				_yaw += TURN_STEP * (1.0 if mouse.button_index == MOUSE_BUTTON_WHEEL_UP else -1.0)
			_:
				return
	elif event.is_action_pressed(&"ui_cancel") or event.is_action_pressed(InputActions.TOGGLE_MOUSE):
		stop()
	elif event.is_action_pressed(InputActions.INTERACT) and _mode == BELT:
		finish_belt()
	else:
		return
	get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if _player == null or not _player.input_enabled or Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		return
	if event.is_action_pressed(InputActions.PLACE_ROBOT):
		place_robot()
	elif event.is_action_pressed(InputActions.PLACE_HOPPER):
		start(&"hopper")
	elif event.is_action_pressed(InputActions.PLACE_BELT):
		start(BELT)
	elif event.is_action_pressed(InputActions.PLACE_BLOCK_COMPACTOR):
		start(&"compactor")
	elif event.is_action_pressed(InputActions.PLACE_TRADING_CHUTE):
		start(&"chute")
	elif event.is_action_pressed(InputActions.CANCEL_BLUEPRINT):
		cancel_in_view()
	else:
		return
	get_viewport().set_input_as_handled()


# Lays belt blueprints from a to b, split into runs no longer than a belt can be.
func _lay(a: Vector3, b: Vector3) -> void:
	if AutomationLine.flat_distance(a, b) < _conveyor.config.belt_min_length:
		message.emit("Too short for a belt. Click a little further away.")
		return
	for run: Dictionary in AutomationLine.split(a, b, _conveyor.config.belt_max_length):
		var from: Vector3 = run["a"]
		var to: Vector3 = run["b"]
		_blueprints.request_place(BELT, from, to, 0.0)


func _run_ok(a: Vector3, b: Vector3) -> bool:
	if AutomationLine.flat_distance(a, b) < _conveyor.config.belt_min_length:
		return false
	for run: Dictionary in AutomationLine.split(a, b, _conveyor.config.belt_max_length):
		var from: Vector3 = run["a"]
		var to: Vector3 = run["b"]
		if _blueprints.refusal(BELT, from, to) != "":
			return false
	return true


# The key of the machine `collider` belongs to ("h:1", "shop", ...), or "".
func _machine_of(collider: Object) -> String:
	if collider is Node and (collider as Node).has_meta(&"machine"):
		var key: String = (collider as Node).get_meta(&"machine")
		return key
	return ""


# Where a belt starts or ends for an aim: at the edge of the machine in
# view (toward `other`, the belt's other end), else the aimed ground
# snapped to a nearby belt end.
func _belt_point(hit: Dictionary, machine: String, other: Vector3) -> Vector3:
	if machine != "":
		var centre: Vector3 = _conveyor.machine_pos(machine)
		if centre != Vector3.INF:
			var toward: Vector3 = other if other != Vector3.INF else _player.global_position
			return AutomationLine.port(centre, toward, _port_radius(machine))
	var aimed: Vector3 = hit["pos"]
	return AutomationLine.snap(aimed, _belt_ends(), _conveyor.config.snap_distance)


# Where the next run starts when it heads for `end`: at the edge of the
# machine the belt started on (facing `end`), else at the last bend.
func _start_toward(end: Vector3) -> Vector3:
	if _from_machine == "":
		return _belt_from
	var centre: Vector3 = _conveyor.machine_pos(_from_machine)
	return AutomationLine.port(centre, end, _port_radius(_from_machine)) if centre != Vector3.INF else _belt_from


# How far from machine `key`'s centre a belt plugs in (m).
func _port_radius(key: String) -> float:
	var radius: float = PORTS.get(key.get_slice(":", 0), 1.0)
	return radius


# Built belts and belt blueprints: their ends are what new belts snap to.
func _belt_ends() -> Array[Dictionary]:
	var ends: Array[Dictionary] = _conveyor.belts.duplicate()
	for bp: Dictionary in _blueprints.blueprints:
		if bp["kind"] == BELT:
			ends.append({"a": bp["a"], "b": bp["b"]})
	return ends
