class_name WorkerView
extends Node3D
## Shows the hired bears from WorkerService state, each standing at its work
## spot (no walking around, so many bears stay cheap to draw): idle bears by
## the job board at camp, diggers at the bottom of their bore, haulers by the
## hopper carrying ice, operators beside the Block Compactor. Each wears its
## outfit (a hard hat and vest, placeholder for the 3 to 4 real outfits in
## docs/ASSET_PLAN.md). Also the job board (E: hire a bear). Read-only:
## pressing E calls request_hire. Must NOT change game state.

const SINK_SPEED: float = 0.6
const OUTFITS: Array[Color] = [Color(1.0, 0.55, 0.1), Color(0.95, 0.85, 0.15), Color(0.2, 0.5, 0.95), Color(0.25, 0.75, 0.35)]

var _workers: WorkerService = null
var _hopper: HopperService = null
var _conveyor: ConveyorService = null
var _robots: RobotService = null
var _nodes: Array[Dictionary] = []  # {"body": Interactable, "bear": PolarBear, "sign": Label3D}
var _board: Interactable = Interactable.new()
var _board_sign: Label3D = null


## Connects to the services and builds the job board at `board_at` (world).
func bind(workers: WorkerService, robots: RobotService, hopper: HopperService, conveyor: ConveyorService,
		board_at: Vector3) -> void:
	_workers = workers
	_robots = robots
	_hopper = hopper
	_conveyor = conveyor
	_build_board(board_at)
	workers.bears_changed.connect(_refresh)
	hopper.hopper_changed.connect(_refresh)
	conveyor.line_changed.connect(_refresh)
	_board.interacted.connect(workers.request_hire)
	GameSession.economy.money_changed.connect(func(_t: int, _d: int, _r: StringName) -> void: _update_board())
	if GameSession.village != null:
		GameSession.village.building_added.connect(func(_i: int, _g: int, _l: bool) -> void: _update_board())
		GameSession.village.reset.connect(_update_board)
	_refresh()


## The job board (tests, screenshots).
func board() -> Interactable:
	return _board


func _process(delta: float) -> void:
	for i: int in mini(_nodes.size(), _workers.bears.size()):
		var role: int = _workers.bears[i]["role"]
		if role != WorkerService.Role.DIGGER:
			continue
		var body: Interactable = _nodes[i]["body"]
		var target: Vector3 = _workers.dig_world(i)
		body.global_position = Vector3(target.x, move_toward(body.global_position.y, target.y, SINK_SPEED * delta), target.z)


func _refresh() -> void:
	while _nodes.size() > _workers.bears.size():
		var gone: Dictionary = _nodes.pop_back()
		(gone["body"] as Node).queue_free()
	while _nodes.size() < _workers.bears.size():
		_nodes.append(_make_bear(_nodes.size()))
	var idle: int = 0
	for i: int in _nodes.size():
		var bear_data: Dictionary = _workers.bears[i]
		var role: int = bear_data["role"]
		var unpaid: bool = bear_data["unpaid"]
		var body: Interactable = _nodes[i]["body"]
		var bear: PolarBear = _nodes[i]["bear"]
		var at: Vector3 = _work_spot(i, role)
		if at == Vector3.INF:
			at = _board.global_position + _board.global_basis.x * (2.0 + idle * 1.1) + _board.global_basis.z * 0.9
			idle += 1
		if role != WorkerService.Role.DIGGER or not body.visible:
			body.global_position = at
		body.visible = true
		bear.pose = PolarBear.Pose.STAND if unpaid or role == WorkerService.Role.IDLE else \
				(PolarBear.Pose.WALK if role == WorkerService.Role.HAULER else PolarBear.Pose.BUILD)
		bear.carry(Color(0.8, 0.92, 1.0), role == WorkerService.Role.HAULER and not unpaid)
		(_nodes[i]["sign"] as Label3D).text = "BEAR %d\n%s%s" % [i + 1, WorkerService.ROLE_NAMES[role], "\nUNPAID" if unpaid else ""]
	_update_board()


# Where a bear with `role` works (world), or INF to stand with the idle bears.
func _work_spot(index: int, role: int) -> Vector3:
	match role:
		WorkerService.Role.DIGGER:
			return _workers.dig_world(index)
		WorkerService.Role.HAULER:
			if _hopper.placed:
				return _hopper.pos + Vector3(1.6 + index * 0.3, 0.0, 1.2)
			if not _robots.robots.is_empty():
				var top: Vector3 = _robots.robot_world(0)
				var dig_y: float = _robots.robots[0]["dig_y"]
				var start: float = _robots.robots[0]["top"]
				return top + Vector3(1.6, start - dig_y, 0.0)
		WorkerService.Role.OPERATOR:
			if _conveyor.compactor_placed:
				var side: Vector3 = Basis(Vector3.UP, _conveyor.compactor_yaw) * Vector3(1.3, 0.0, 0.4 + index * 0.2)
				return _conveyor.compactor_pos + side
	return Vector3.INF


func _make_bear(index: int) -> Dictionary:
	var body: Interactable = Interactable.new()
	body.name = "Bear%d" % (index + 1)
	body.set_meta(&"bear_index", index)
	body.prompt = "Right-click: give this bear a job"
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(0.9, 1.8, 0.9)
	shape.shape = box
	shape.position = Vector3(0.0, 0.9, 0.0)
	body.add_child(shape)
	var bear: PolarBear = PolarBear.new()
	body.add_child(bear)
	var outfit: int = _workers.bears[index]["outfit"]
	var color: StandardMaterial3D = AutomationModels.material("robot").duplicate() as StandardMaterial3D
	color.albedo_color = OUTFITS[outfit % OUTFITS.size()]
	var hat: MeshInstance3D = MeshInstance3D.new()
	var hat_mesh: CylinderMesh = CylinderMesh.new()
	hat_mesh.top_radius = 0.2
	hat_mesh.bottom_radius = 0.3
	hat_mesh.height = 0.16
	hat.mesh = hat_mesh
	hat.material_override = color
	hat.position = Vector3(0.0, 1.66, 0.02)
	bear.add_child(hat)
	var vest: MeshInstance3D = MeshInstance3D.new()
	var vest_mesh: BoxMesh = BoxMesh.new()
	vest_mesh.size = Vector3(0.62, 0.42, 0.5)
	vest.mesh = vest_mesh
	vest.material_override = color
	vest.position = Vector3(0.0, 0.95, 0.03)
	bear.add_child(vest)
	add_child(body)
	body.visible = false
	return {"body": body, "bear": bear, "sign": AutomationModels.sign(body, Vector3(0.0, 2.25, 0.0))}


func _build_board(at: Vector3) -> void:
	_board.name = "BearJobBoard"
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(1.4, 1.6, 0.3)
	shape.shape = box
	shape.position = Vector3(0.0, 0.8, 0.0)
	_board.add_child(shape)
	var model: Node3D = Node3D.new()
	_board.add_child(model)
	for x: float in [-0.6, 0.6]:
		var post: MeshInstance3D = MeshInstance3D.new()
		var post_mesh: BoxMesh = BoxMesh.new()
		post_mesh.size = Vector3(0.1, 1.6, 0.1)
		post.mesh = post_mesh
		post.material_override = AutomationModels.material("dark")
		post.position = Vector3(x, 0.8, 0.0)
		model.add_child(post)
	var panel: MeshInstance3D = MeshInstance3D.new()
	var panel_mesh: BoxMesh = BoxMesh.new()
	panel_mesh.size = Vector3(1.4, 0.8, 0.06)
	panel.mesh = panel_mesh
	panel.material_override = AutomationModels.material("hopper")
	panel.position = Vector3(0.0, 1.25, 0.0)
	model.add_child(panel)
	_board_sign = AutomationModels.sign(_board, Vector3(0.0, 2.5, 0.0))
	add_child(_board)
	_board.global_position = at


func _update_board() -> void:
	var locked: bool = not _workers.hire_unlocked()
	_board_sign.text = "BEAR WORKERS\n%s\nwage %s a day each" % [
		("build %d igloos in Bearville (%d/%d)" % [_workers.config.igloos_needed,
				mini(_workers.igloos_built(), _workers.config.igloos_needed), _workers.config.igloos_needed]) if locked else "E: hire a bear (%s)" % Format.money(_workers.next_cost()),
		Format.money(_workers.config.daily_fee)]
	_board.prompt = "E: hire a bear from Bearville for %s (then right-click it to give it a job)" % Format.money(_workers.next_cost())
