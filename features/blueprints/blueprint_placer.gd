class_name BlueprintPlacer
extends Node3D
## The local player's builder, the same for everything you can build (Avery):
## start(kind) shows a see-through blueprint that follows the mouse, red where
## it can't go; left-click places it there, the wheel turns it, Esc or
## right-click stops. Then E on the blueprint fills it with ice
## (BlueprintView). X cancels the blueprint in view, or takes down a built
## thing whose body has one of the `take_downs` metas.
## What each thing is, and where it fits, comes from its BlueprintKind.
## AutomationPlacer adds belts and the quick keys.
## Must NOT change game state (only calls request_*).

## Emitted with a hint for the HUD.
signal message(text: String)
## Emitted when placing starts or stops (the level holds the tools meanwhile).
signal placing_changed(active: bool)

const TURN_STEP: float = PI / 12.0

## X on a built thing: body meta name -> Callable(index: int) that asks to
## take it down. Filled in by the level.
var take_downs: Dictionary[StringName, Callable] = {}

var _blueprints: BlueprintService = null
var _player: PlayerController = null
var _reach: float = 0.0
var _mode: StringName = &""
var _turn: float = 0.0
var _problem: String = ""
var _ghost: BlueprintGhost = BlueprintGhost.new()


## Connects to the service and the player it acts for; `reach` = how far
## from your eyes you can place (m).
func bind_builder(blueprints: BlueprintService, player: PlayerController, reach: float) -> void:
	_blueprints = blueprints
	_player = player
	_reach = reach
	_ghost.name = "Ghost"
	add_child(_ghost)


## The kind being placed (&"hopper", &"ladder", ...) or &"" (not placing).
func mode() -> StringName:
	return _mode


## Why the blueprint can't go where the player looks ("" if it can, or not placing).
func problem() -> String:
	return _problem


## The outline that follows the mouse (tests, debug).
func ghost() -> BlueprintGhost:
	return _ghost


## What the HUD shows while placing ("" when not placing).
func hint() -> String:
	if _mode == &"":
		return ""
	return "Place the %s blueprint (%s). Wheel: turn it" % [
		_blueprints.kind(_mode).title, _blueprints.cost_text(_mode)]


## Starts placing `kind`.
func start(kind: StringName) -> void:
	var why: String = _blueprints.kind_refusal(kind)
	if why != "":
		stop()
		message.emit(why)
		return
	_mode = kind
	_turn = 0.0
	_problem = ""
	_ghost.clear()
	placing_changed.emit(true)


## Stops placing.
func stop() -> void:
	if _mode == &"":
		return
	_mode = &""
	_problem = ""
	_ghost.clear()
	placing_changed.emit(false)


## Where the player looks (world) and what is there: {"pos", "normal", "collider"}, or
## empty if nothing is within reach. `through_blueprints`: look past
## blueprints that aren't built yet.
func aim(through_blueprints: bool = false) -> Dictionary:
	var camera: Camera3D = _player.camera
	var from: Vector3 = camera.global_position
	var to: Vector3 = from - camera.global_basis.z * _reach
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from, to,
			PhysicsLayers.WORLD | PhysicsLayers.ICE | PhysicsLayers.ICE_WALK | PhysicsLayers.INTERACTABLE)
	query.collide_with_areas = false
	var skip: Array[RID] = [_player.get_rid()]
	while true:
		query.exclude = skip
		var hit: Dictionary = _player.get_world_3d().direct_space_state.intersect_ray(query)
		if hit.is_empty():
			return {}
		if not through_blueprints or not (hit["collider"] as Node).has_meta(&"blueprint_id"):
			return {"pos": hit["position"], "normal": hit["normal"], "collider": hit["collider"]}
		skip.append(hit["rid"])
	return {}


## Where the thing being placed would stand: {"a", "b", "yaw"}, or empty if
## the player looks at nothing.
func placement() -> Dictionary:
	var hit: Dictionary = aim(true)
	if hit.is_empty():
		return {}
	var at: BlueprintAim = BlueprintAim.new()
	at.from = _player.camera.global_position
	at.dir = -_player.camera.global_basis.z
	at.pos = hit["pos"]
	at.normal = hit["normal"]
	at.feet = _player.global_position
	at.yaw = _player.global_rotation.y + _turn
	at.space = _player.get_world_3d().direct_space_state
	at.exclude = [_player.get_rid()]
	return _blueprints.kind(_mode).fit.call(at)


## Left-click while placing: places the blueprint where the outline is.
func click() -> void:
	if _mode == &"":
		return
	var at: Dictionary = placement()
	if at.is_empty():
		message.emit("Look at the ground where the %s should go." % _blueprints.kind(_mode).title.to_lower())
		return
	_blueprints.request_place(_mode, at["a"] as Vector3, at["b"] as Vector3, at["yaw"] as float)


## X: cancels the blueprint in view, or takes down the built thing in view.
func cancel_in_view() -> void:
	var node: Node = aim().get("collider") as Node
	while node != null:
		if node.has_meta(&"blueprint_id"):
			var id: int = node.get_meta(&"blueprint_id")
			_blueprints.request_cancel(id)
			return
		for meta: StringName in take_downs:
			if node.has_meta(meta):
				var index: int = node.get_meta(meta)
				take_downs[meta].call(index)
				return
		node = node.get_parent()


func _process(_delta: float) -> void:
	if _mode == &"" or not is_instance_valid(_player):
		return
	if not _player.input_enabled:
		stop()  # a menu opened
		return
	_show_preview()


# Moves the outline to where the player looks. Belts have their own.
func _show_preview() -> void:
	var full: String = _blueprints.kind_refusal(_mode)
	if full != "":  # the last one the team may build was just placed
		stop()
		return
	var at: Dictionary = placement()
	if at.is_empty():
		_problem = ""
		_ghost.clear()
		return
	var a: Vector3 = at["a"]
	var b: Vector3 = at["b"]
	_problem = _blueprints.refusal(_mode, a, b)
	_ghost.show_kind(_blueprints.kind(_mode), a, b, at["yaw"] as float, _problem == "")


func _input(event: InputEvent) -> void:
	if _mode == &"" or not is_instance_valid(_player) or Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		return
	var mouse: InputEventMouseButton = event as InputEventMouseButton
	if mouse != null and mouse.pressed:
		match mouse.button_index:
			MOUSE_BUTTON_LEFT:
				click()
			MOUSE_BUTTON_RIGHT:
				stop()
			MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN:
				_turn += TURN_STEP * (1.0 if mouse.button_index == MOUSE_BUTTON_WHEEL_UP else -1.0)
			_:
				return
	elif event.is_action_pressed(&"ui_cancel") or event.is_action_pressed(InputActions.TOGGLE_MOUSE):
		stop()
	else:
		return
	get_viewport().set_input_as_handled()
