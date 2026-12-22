class_name AutomationPlacer
extends BlueprintPlacer
## The local player's builder with everything automation adds to it: conveyor
## belts and the quick keys (L, C, H, G, V, M). Everything else follows the
## mouse and is placed by BlueprintPlacer. Picking a conveyor belt: click the
## machine it starts from (or the ground), then click the ground for each
## bend, and click a machine to end it there (or press E to stop). Each run
## is a paid belt blueprint, with arrows the way the ice will ride. X on a
## belt takes it down. G on a robot picks it up.
## Added to the local player by the level. Only calls request_*.
## Must NOT change game state.

const BELT: StringName = &"belt"
## Build menu / quick key action -> the blueprint kind it starts.
const KEYS: Dictionary[StringName, StringName] = {
	InputActions.PLACE_LADDER: &"ladder",
	InputActions.PLACE_MACHINE: &"ice_compactor",
	InputActions.PLACE_ROPE: &"rappel_rope",
	InputActions.PLACE_BEAM: &"support_beam",
	InputActions.PLACE_HOPPER: &"hopper",
	InputActions.PLACE_BELT: BELT,
	InputActions.PLACE_BLOCK_COMPACTOR: &"compactor",
	InputActions.PLACE_TRADING_CHUTE: &"chute",
}
## A belt starts or ends this far (m) from a machine's centre, by kind.
const PORTS: Dictionary[String, float] = {"h": 1.35, "c": 1.0, "t": 1.0, "shop": 1.4}

var _robots: RobotService = null
var _conveyor: ConveyorService = null
## Belt mode: where the next belt starts (INF: not started), and the machine it started on.
var _belt_from: Vector3 = Vector3.INF
var _from_machine: String = ""
var _preview: AutomationPreview = AutomationPreview.new()


## Connects to the services and the player it acts for.
func bind(robots: RobotService, conveyor: ConveyorService, blueprints: BlueprintService, player: PlayerController) -> void:
	_robots = robots
	_conveyor = conveyor
	bind_builder(blueprints, player, robots.config.place_reach)
	take_downs[&"belt_index"] = conveyor.request_remove_belt
	take_downs[&"robot_index"] = robots.request_pick_up
	_preview.name = "Preview"
	add_child(_preview)
	_preview.setup(conveyor.config.belt_speed)


## True while a belt's start is set and its end is not.
func is_laying_belt() -> bool:
	return _mode == BELT and _belt_from != Vector3.INF


## What the HUD shows while placing ("" when not placing).
func hint() -> String:
	if _mode == BELT:
		return "Click the machine the belt starts from (or the ground)" if _belt_from == Vector3.INF \
				else "Click the ground for a bend, click a machine to end the belt there. E: done. Esc: stop"
	return super()


## Starts placing `kind` (a BlueprintService kind: &"hopper", &"ladder", &"splitter", &"belt", ...).
func start(kind: StringName) -> void:
	_belt_from = Vector3.INF
	_from_machine = ""
	_preview.hide_all()
	super(kind)
	if _mode == BELT:
		message.emit(hint())


## Stops placing.
func stop() -> void:
	_belt_from = Vector3.INF
	_preview.hide_all()
	super()


## G: picks up the robot in view, or starts placing one.
func robot_key() -> void:
	var collider: Node = aim().get("collider") as Node
	if collider != null and collider.has_meta(&"robot_index"):
		var index: int = collider.get_meta(&"robot_index")
		_robots.request_pick_up(index)
	else:
		start(&"robot")


## Left-click while placing: places the blueprint, or the next belt run.
func click() -> void:
	if _mode != BELT:
		super()
		return
	var hit: Dictionary = aim()
	if hit.is_empty():
		message.emit("Look at the snow beside the pit.")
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


## The preview (tests, debug).
func preview() -> AutomationPreview:
	return _preview


# Belts show a post where they start and a see-through belt; the rest is an outline.
func _show_preview() -> void:
	if _mode != BELT:
		super()
		return
	var hit: Dictionary = aim()
	if hit.is_empty():
		_preview.hide_all()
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
	if _mode == BELT and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and event.is_action_pressed(InputActions.INTERACT):
		finish_belt()
		get_viewport().set_input_as_handled()
		return
	super(event)


func _unhandled_input(event: InputEvent) -> void:
	if _player == null or not _player.input_enabled or Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		return
	if event.is_action_pressed(InputActions.PLACE_ROBOT):
		robot_key()
	elif event.is_action_pressed(InputActions.CANCEL_BLUEPRINT):
		cancel_in_view()
	else:
		var kind: StringName = &""
		for action: StringName in KEYS:
			if event.is_action_pressed(action):
				kind = KEYS[action]
		if kind == &"":
			return
		start(kind)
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
