class_name AutomationView
extends Node3D
## Shows the Ice Robots from the services' state: each robot at the bottom
## of its bore (sinking smoothly as it digs) with a tripod and cable at the
## surface, aiming its launcher at the nearest Hopper, and chunks of ice
## flying in an arc to the hopper it launched at. The hoppers, belts and
## other machines are YardView. Pressing E calls request_*. Read-only
## otherwise. Must NOT change game state itself.

## A hint for the HUD.
signal message(text: String)

const SINK_SPEED: float = 0.6  # m/s the robot model follows its bore down

var _robots: RobotService = null
var _hopper: HopperService = null
var _robot_nodes: Array[Dictionary] = []  # {"body": Interactable, "model", "tripod", "cable", "sign"}
var _moving: Array[Dictionary] = []  # {"node", "a", "b", "h", "t", "dur"}


## Connects to the services and builds what is placed. Called once by the level.
func bind(robots: RobotService, hopper: HopperService) -> void:
	_robots = robots
	_hopper = hopper
	robots.robots_changed.connect(_on_robots_changed)
	robots.launched.connect(_on_launched)
	hopper.layout_changed.connect(_on_robots_changed)  # aim the launchers
	_on_robots_changed()


## World point a hopper standing at `at` catches ice at (the top of its funnel).
static func hopper_mouth(at: Vector3) -> Vector3:
	return at + Vector3.UP * AutomationModels.HOPPER_TOP


## Number of ice pieces in the air or on the belts right now (tests, debug).
func moving_count() -> int:
	return _moving.size()


## Dev tools (screenshots): spreads the pieces now in the air along their
## flight, so a still picture shows the whole arc.
func spread_flights() -> void:
	var n: int = 0
	for entry: Dictionary in _moving:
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
		var nearest: int = _nearest_hopper(surface)
		if nearest >= 0:
			var mouth: Vector3 = hopper_mouth(_hopper.hoppers[nearest]["pos"] as Vector3)
			var aim: Vector3 = mouth - barrel.global_position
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


func _on_launched(index: int, amount: float, seconds: float, at: Vector3) -> void:
	if index >= _robot_nodes.size():
		return
	var barrel: Node3D = (_robot_nodes[index]["model"] as Node3D).get_node("Barrel")
	var from: Vector3 = barrel.global_position
	var to: Vector3 = hopper_mouth(at)
	var size: float = clampf(pow(amount / 1000.0, 1.0 / 3.0) * 1.3, 0.2, 0.5)
	for piece: int in 3:
		var cube: MeshInstance3D = AutomationModels.ice_cube(size * (0.6 + 0.2 * piece))
		add_child(cube)
		cube.global_position = from
		var spread: Vector3 = Vector3(randf_range(-0.3, 0.3), 0.0, randf_range(-0.3, 0.3))
		_moving.append({"node": cube, "a": from, "b": to + spread, "t": -0.12 * piece, "dur": seconds,
			"h": _robots.config.arc_height + absf(to.y - from.y) * 0.5})


func _nearest_hopper(from: Vector3) -> int:
	var best: int = -1
	var best_d: float = INF
	for i: int in _hopper.hoppers.size():
		var d: float = from.distance_to(_hopper.hoppers[i]["pos"] as Vector3)
		if d < best_d:
			best = i
			best_d = d
	return best
