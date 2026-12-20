class_name AutomationView
extends Node3D
## Shows automation from the services' state: each Ice Robot at the bottom
## of its bore (sinking smoothly as it digs) with a tripod and cable at the
## surface, chunks of ice flying in an arc from robots to the Hopper, the
## hopper filling up, the conveyor belts with loads riding them, and the
## Block Compactor pressing blocks. Pressing E calls request_*. Read-only
## otherwise. Must NOT change game state itself.

## A hint for the HUD.
signal message(text: String)

const SINK_SPEED: float = 0.6  # m/s the robot model follows its bore down

var _robots: RobotService = null
var _hopper: HopperService = null
var _conveyor: ConveyorService = null
var _robot_nodes: Array[Dictionary] = []  # {"body": Interactable, "model", "tripod", "cable", "sign"}
var _hopper_body: Interactable = Interactable.new()
var _hopper_sign: SignTag = null
var _compactor_body: Interactable = Interactable.new()
var _compactor_sign: SignTag = null
var _belts: Node3D = Node3D.new()
var _moving: Array[Dictionary] = []  # {"node", "points" or "a"/"b"/"h", "t", "dur"}


## Connects to the services and builds what is placed. Called once by the level.
func bind(robots: RobotService, hopper: HopperService, conveyor: ConveyorService) -> void:
	_robots = robots
	_hopper = hopper
	_conveyor = conveyor
	_belts.name = "Belts"
	add_child(_belts)
	_build_body(_hopper_body, AutomationModels.hopper(), Vector3(2.6, 2.6, 2.6), 1.3)
	_hopper_sign = AutomationModels.sign(_hopper_body, Vector3(0.0, 3.3, 0.0))
	_hopper_body.interacted.connect(hopper.request_take)
	_build_body(_compactor_body, AutomationModels.compactor(), AutomationModels.COMPACTOR_SIZE, AutomationModels.COMPACTOR_SIZE.y * 0.5)
	_compactor_sign = AutomationModels.sign(_compactor_body, Vector3(0.0, 3.0, 0.0))
	_compactor_body.interacted.connect(conveyor.request_take_blocks)
	robots.robots_changed.connect(_on_robots_changed)
	robots.launched.connect(_on_launched)
	hopper.hopper_changed.connect(_on_hopper_changed)
	conveyor.line_changed.connect(_on_line_changed)
	conveyor.compactor_filled.connect(func(_l: float) -> void: _update_compactor_sign())
	conveyor.stock_changed.connect(func(_l: float) -> void: _update_compactor_sign())
	conveyor.load_released.connect(_on_load_released)
	conveyor.block_pressed.connect(_on_block_pressed)
	_on_robots_changed()
	_on_hopper_changed()
	_on_line_changed()


## World point the hopper catches ice at (the top of its funnel).
func hopper_mouth() -> Vector3:
	return _hopper.pos + Vector3.UP * AutomationModels.HOPPER_TOP


## The arrows drawn on belt `index` (tests, debug), or null.
func belt_arrows(index: int) -> BeltArrows:
	for child: Node in _belts.get_children():
		var at: int = child.get_meta(&"belt_index", -1)
		if not child is Interactable and at == index and not child.is_queued_for_deletion():
			return child.get_node("Arrows") as BeltArrows
	return null


## Number of ice pieces in the air or on the belts right now (tests, debug).
func moving_count() -> int:
	return _moving.size()


## Dev tools (screenshots): spreads the pieces now in the air along their
## flight, so a still picture shows the whole arc.
func spread_flights() -> void:
	var n: int = 0
	for entry: Dictionary in _moving:
		if not entry.has("points"):
			var dur: float = entry["dur"]
			entry["t"] = dur * fmod(0.08 + n * 0.13, 0.9)
			n += 1


func _process(delta: float) -> void:
	for i: int in _robot_nodes.size():
		if i >= _robots.robots.size():
			break
		var nodes: Dictionary = _robot_nodes[i]
		var body: Interactable = nodes["body"]
		var target: Vector3 = _robots.robot_world(i)
		body.global_position = Vector3(target.x, move_toward(body.global_position.y, target.y, SINK_SPEED * delta), target.z)
		var model: Node3D = nodes["model"]
		var done: bool = _robots.robots[i]["done"]
		if not done:
			(model.get_node("Drill") as Node3D).rotate_y(delta * 9.0)
		AutomationModels.aim_strut(nodes["cable"] as MeshInstance3D, (nodes["tripod"] as Node3D).global_position + Vector3.UP * 1.9,
				body.global_position + Vector3.UP * 1.15)
	for i: int in range(_moving.size() - 1, -1, -1):
		var entry: Dictionary = _moving[i]
		entry["t"] += delta
		var node: Node3D = entry["node"]
		var t: float = entry["t"]
		var dur: float = entry["dur"]
		var f: float = clampf(t / dur, 0.0, 1.0)
		if entry.has("points"):
			var points: PackedVector3Array = entry["points"]
			var length: float = entry["length"]
			node.global_position = AutomationLine.point_along(points, f * length) + Vector3.UP * (AutomationModels.BELT_HEIGHT + 0.2)
		else:
			var a: Vector3 = entry["a"]
			var b: Vector3 = entry["b"]
			var h: float = entry["h"]
			node.global_position = a.lerp(b, f) + Vector3.UP * (4.0 * h * f * (1.0 - f))
			node.rotate(Vector3(1.0, 0.7, 0.3).normalized(), delta * 5.0)
		if f >= 1.0:
			node.queue_free()
			_moving.remove_at(i)


func _build_body(body: Interactable, model: Node3D, size: Vector3, centre_y: float) -> void:
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = size
	shape.shape = box
	shape.name = "Shape"
	shape.position = Vector3(0.0, centre_y, 0.0)
	body.add_child(shape)
	model.name = "Model"
	body.add_child(model)
	add_child(body)
	_show_body(body, false)


# A machine that isn't placed is hidden AND has no collision: a hidden body
# still blocks the player and catches the E aim (B-023).
func _show_body(body: Interactable, shown: bool) -> void:
	body.visible = shown
	(body.get_node("Shape") as CollisionShape3D).set_deferred(&"disabled", not shown)


func _on_robots_changed() -> void:
	while _robot_nodes.size() > _robots.robots.size():
		var gone: Dictionary = _robot_nodes.pop_back()
		(gone["body"] as Node).queue_free()
		(gone["tripod"] as Node).queue_free()
	while _robot_nodes.size() < _robots.robots.size():
		_robot_nodes.append(_make_robot(_robot_nodes.size()))
	for i: int in _robot_nodes.size():
		var nodes: Dictionary = _robot_nodes[i]
		var robot: Dictionary = _robots.robots[i]
		var tripod: Node3D = nodes["tripod"]
		var surface: Vector3 = _robots.robot_world(i)
		var top: float = robot["top"]
		var dig_y: float = robot["dig_y"]
		tripod.global_position = Vector3(surface.x, surface.y + top - dig_y, surface.z)
		var body: Interactable = nodes["body"]
		if not body.visible or Vector2(body.global_position.x, body.global_position.z).distance_to(Vector2(surface.x, surface.z)) > 0.05:
			body.global_position = surface  # new or moved robot: no sinking animation
			_show_body(body, true)
		var bin: float = robot["bin"]
		var status: String = _robots.status_text(i)
		var tag: SignTag = nodes["sign"]
		tag.text = "ICE ROBOT %d\n%s\nbin %s" % [i + 1, status, IceWeight.of(bin, _robots.config.bin_capacity)]
		tag.position.y = _robots.config.sign_height + tag.backing_size().y * 0.5
		body.prompt = "E: empty the robot's bin into your pack (%s)   G: pick the robot up" % IceWeight.text(bin)
		var barrel: Node3D = (nodes["model"] as Node3D).get_node("Barrel")
		if _hopper.placed:
			var aim: Vector3 = hopper_mouth() - barrel.global_position
			aim.y = maxf(aim.y, 0.0) + 8.0
			barrel.look_at(barrel.global_position + aim, Vector3.FORWARD if absf(aim.normalized().y) > 0.99 else Vector3.UP)


func _make_robot(index: int) -> Dictionary:
	var body: Interactable = Interactable.new()
	body.name = "IceRobot%d" % (index + 1)
	body.set_meta(&"robot_index", index)
	var model: Node3D = AutomationModels.robot(_robots.config.bore_radius)
	_build_body(body, model, Vector3(1.0, 1.4, 1.0), 0.7)
	body.interacted.connect(func() -> void: _robots.request_empty_bin(index))
	var tripod: Node3D = AutomationModels.tripod()
	tripod.name = "RobotTripod%d" % (index + 1)
	add_child(tripod)
	var cable: MeshInstance3D = AutomationModels.strut(self, 0.025, AutomationModels.material("dark"))
	cable.top_level = true
	return {"body": body, "model": model, "tripod": tripod, "cable": cable,
		"sign": AutomationModels.sign(tripod, Vector3(0.0, _robots.config.sign_height, 0.0))}


func _on_launched(index: int, amount: float, seconds: float) -> void:
	if index >= _robot_nodes.size() or not _hopper.placed:
		return
	var barrel: Node3D = (_robot_nodes[index]["model"] as Node3D).get_node("Barrel")
	var from: Vector3 = barrel.global_position
	var to: Vector3 = hopper_mouth()
	var size: float = clampf(pow(amount / 1000.0, 1.0 / 3.0) * 1.3, 0.2, 0.5)
	for piece: int in 3:
		var cube: MeshInstance3D = AutomationModels.ice_cube(size * (0.6 + 0.2 * piece))
		add_child(cube)
		cube.global_position = from
		var spread: Vector3 = Vector3(randf_range(-0.3, 0.3), 0.0, randf_range(-0.3, 0.3))
		_moving.append({"node": cube, "a": from, "b": to + spread, "t": -0.12 * piece, "dur": seconds,
			"h": _robots.config.arc_height + absf(to.y - from.y) * 0.5})


func _on_hopper_changed() -> void:
	_show_body(_hopper_body, _hopper.placed)
	_hopper_body.global_position = _hopper.pos
	_hopper_body.rotation.y = _hopper.yaw
	var fill: Node3D = _hopper_body.get_node("Model/Fill")
	var share: float = clampf(_hopper.litres / _hopper.config.hopper_capacity, 0.0, 1.0)
	fill.visible = share > 0.005
	fill.scale = Vector3(lerpf(0.4, 1.0, share), maxf(share, 0.01), lerpf(0.4, 1.0, share))
	fill.position.y = 1.6 + share * 0.5
	var on_line: bool = _hopper.mode == HopperService.Mode.LINE
	var to_shop: bool = _conveyor.line["to_store"]
	_hopper_sign.text = "HOPPER\n%s\n%s" % [IceWeight.of(_hopper.litres, _hopper.config.hopper_capacity),
			("belt to: " + ("THE BEAR SHOP" if to_shop else "BLOCK COMPACTOR")) if on_line else "waiting for a hauler bear"]
	_hopper_body.prompt = "E: fill your pack from the hopper (%s)" % IceWeight.text(_hopper.litres)
	_on_robots_changed()  # aim the launchers


func _on_line_changed() -> void:
	for child: Node in _belts.get_children():
		child.queue_free()
	var flows: Array[Dictionary] = AutomationLine.flow_all(_conveyor.belts, [_conveyor.line, _conveyor.block_line])
	for i: int in _conveyor.belts.size():
		var a: Vector3 = flows[i]["from"]
		var b: Vector3 = flows[i]["to"]
		var live: bool = flows[i]["live"]
		var body: Interactable = Interactable.new()
		body.set_meta(&"belt_index", i)
		body.prompt = "N: pick up this belt   (%s)" % ("ice rides the way the green arrows point" if live
				else "not joined to a line yet")
		var flat: Vector3 = Vector3(b.x - a.x, 0.0, b.z - a.z)
		var shape: CollisionShape3D = CollisionShape3D.new()
		var box: BoxShape3D = BoxShape3D.new()
		box.size = Vector3(AutomationModels.BELT_WIDTH, 0.3, maxf(flat.length(), 0.1))
		shape.shape = box
		body.add_child(shape)
		_belts.add_child(body)
		body.global_transform = Transform3D(Basis.looking_at(flat.normalized(), Vector3.UP) if flat.length() > 0.01 else Basis.IDENTITY,
				(a + b) * 0.5 + Vector3.UP * AutomationModels.BELT_HEIGHT)
		var model: Node3D = AutomationModels.belt(a, b, live, _conveyor.config.belt_speed)
		model.set_meta(&"belt_index", i)
		_belts.add_child(model)
		model.global_position = a
	_show_body(_compactor_body, _conveyor.compactor_placed)
	_compactor_body.global_position = _conveyor.compactor_pos
	_compactor_body.rotation.y = _conveyor.compactor_yaw
	_update_compactor_sign()


func _update_compactor_sign() -> void:
	var linked: bool = _conveyor.is_connected_to(_hopper) and not _conveyor.line["to_store"]
	var stock: float = _conveyor.stock_litres
	_compactor_sign.text = "BLOCK COMPACTOR\n%s\n%s\n%s" % [IceWeight.of(_conveyor.compactor_litres, _conveyor.config.block_litres),
			"line connected" if linked else "lay belts from the hopper to here (N)",
			"blocks ride the belt to the shop" if _conveyor.blocks_ride_to_store() else "blocks waiting: %s" % IceWeight.text(stock)]
	_compactor_body.prompt = "E: take the blocks into your pack (%s)" % IceWeight.text(stock)


func _on_load_released(amount: float, seconds: float) -> void:
	var points: PackedVector3Array = _conveyor.line["points"]
	if points.size() < 2:
		return
	var cube: MeshInstance3D = AutomationModels.ice_cube(clampf(pow(amount / 1000.0, 1.0 / 3.0), 0.15, 0.4))
	add_child(cube)
	var length: float = _conveyor.line["length"]
	_moving.append({"node": cube, "points": points, "length": length, "t": 0.0, "dur": maxf(seconds, 0.1)})


func _on_block_pressed(dollars: int) -> void:
	if not _compactor_body.visible:
		return
	var block: MeshInstance3D = AutomationModels.ice_cube(0.55)
	_compactor_body.add_child(block)
	block.position = Vector3(0.0, 0.7, AutomationModels.COMPACTOR_SIZE.z * 0.5 + 0.4)
	var label: SignTag = AutomationModels.sign(_compactor_body, block.position + Vector3.UP * 0.6, UiStyle.config().green)
	label.text = "+%s" % Format.money(dollars)
	var tween: Tween = create_tween().set_parallel()
	tween.tween_property(block, "position:y", 1.6, 1.6)
	tween.tween_property(label, "position:y", 2.4, 1.6)
	tween.chain().tween_callback(func() -> void:
		block.queue_free()
		label.queue_free())
