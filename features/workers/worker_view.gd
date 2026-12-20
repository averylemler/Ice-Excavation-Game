class_name WorkerView
extends Node3D
## Shows the hired bears from WorkerService state: idle bears by the job
## board at camp, diggers at the bottom of their bore, operators beside the
## Block Compactor, and haulers walking their trips (WorkerHaulers: from the
## bear shop to a bore, down its ladder and back with a block of ice; on the
## ground where they walk, straight down and up where they climb), or
## waiting by the shop. The dig marks players set are flags. Each wears its
## outfit (a hard hat and vest, placeholder for the 3 to 4 real outfits in
## docs/ASSET_PLAN.md). Also the job board (E opens the bear list, where
## you hire bears and give them jobs). Read-only. Must NOT change game state.

## The player pressed E on the job board (the level opens the bear list).
signal board_used()

const SINK_SPEED: float = 0.6
const STEP_SPEED: float = 4.0
const OUTFITS: Array[Color] = [Color(1.0, 0.55, 0.1), Color(0.95, 0.85, 0.15), Color(0.2, 0.5, 0.95), Color(0.25, 0.75, 0.35)]

var _workers: WorkerService = null
var _hopper: HopperService = null
var _conveyor: ConveyorService = null
var _robots: RobotService = null
var _nodes: Array[Dictionary] = []  # {"body": Interactable, "bear": PolarBear, "sign": SignTag}
var _board: Interactable = Interactable.new()
var _board_sign: Label3D = null
var _board_title: Label3D = null
var _board_panel: MeshInstance3D = null
var _walked: Array[float] = []  # seconds into each bear's trip, on this PC
var _marks: Node3D = Node3D.new()


## Connects to the services and builds the job board at `board_at` (world).
func bind(workers: WorkerService, robots: RobotService, hopper: HopperService, conveyor: ConveyorService,
		board_at: Vector3) -> void:
	_workers = workers
	_robots = robots
	_hopper = hopper
	_conveyor = conveyor
	_build_board(board_at)
	workers.bears_changed.connect(_refresh)
	workers.haulers.trips_changed.connect(_on_trips_changed)
	workers.marks.marks_changed.connect(_show_marks)
	_marks.name = "DigMarks"
	add_child(_marks)
	hopper.hopper_changed.connect(_refresh)
	conveyor.line_changed.connect(_refresh)
	_board.interacted.connect(board_used.emit)
	GameSession.economy.money_changed.connect(func(_t: int, _d: int, _r: StringName) -> void: _update_board())
	if GameSession.village != null:
		GameSession.village.building_added.connect(func(_i: int, _g: int, _l: bool) -> void: _update_board())
		GameSession.village.reset.connect(_update_board)
	_refresh()
	_show_marks()


## The job board (tests, screenshots).
func board() -> Interactable:
	return _board


## Bear `index`'s body (tests, screenshots).
func bear_body(index: int) -> Node3D:
	return _nodes[index]["body"] if index < _nodes.size() else null


func _process(delta: float) -> void:
	for i: int in mini(_nodes.size(), _workers.bears.size()):
		var role: int = _workers.bears[i]["role"]
		var body: Interactable = _nodes[i]["body"]
		if role == WorkerService.Role.DIGGER:
			var target: Vector3 = _workers.dig_world(i)
			body.global_position = Vector3(target.x, move_toward(body.global_position.y, target.y, SINK_SPEED * delta), target.z)
		elif role == WorkerService.Role.HAULER:
			_walk(i, body, delta)


# Moves hauler `index` along its trip, or keeps it by the shop.
func _walk(index: int, body: Node3D, delta: float) -> void:
	var trip: Dictionary = _workers.haulers.trip(index)
	var bear: PolarBear = _nodes[index]["bear"]
	var shop: Vector3 = _workers.drop_world(index)
	if trip.is_empty():
		body.global_position = shop + Vector3(1.0 + index * 0.9, 0.0, 0.6)
		bear.face(shop - body.global_position)
		return
	var unpaid: bool = _workers.bears[index]["unpaid"]
	_walked.resize(_nodes.size())
	if not unpaid:
		_walked[index] += delta
	var config: WorkerConfig = _workers.config
	var start: Vector3 = trip["shop"]
	var at: Vector3 = WorkerHaul.position_at(config, start, trip, _walked[index])
	var leg: int = WorkerHaul.leg_at(config, start, trip, _walked[index])
	var top: Vector3 = trip["top"]
	if leg == WorkerHaul.Leg.WALK_OUT or leg == WorkerHaul.Leg.WALK_BACK:
		var ground: float = top.y if Vector2(at.x - top.x, at.z - top.z).length() < config.dig.bore_radius + 0.4 \
				else _workers.ground_y(at, start.y)
		body.global_position = Vector3(at.x, move_toward(body.global_position.y, ground, STEP_SPEED * delta), at.z)
		bear.face(WorkerHaul.heading_at(config, start, trip, _walked[index]) - at)
	else:
		body.global_position = at
		var yaw: float = trip["yaw"]
		bear.face(Vector3(-sin(yaw), 0.0, -cos(yaw)))
	bear.pose = PolarBear.Pose.STAND if unpaid or leg == WorkerHaul.Leg.PICK_UP else PolarBear.Pose.WALK
	var carry: float = trip["carry"]
	bear.carry(Color(0.8, 0.92, 1.0), carry > 0.01)


func _on_trips_changed() -> void:
	_walked.resize(_workers.haulers.trips.size())
	for i: int in _walked.size():
		var trip: Dictionary = _workers.haulers.trip(i)
		_walked[i] = trip["t"] if not trip.is_empty() else 0.0


func _show_marks() -> void:
	for child: Node in _marks.get_children():
		child.queue_free()
	var marks: WorkerMarks = _workers.marks
	for i: int in marks.count():
		var flag: Node3D = Node3D.new()
		flag.name = "DigMark%d" % (i + 1)
		_marks.add_child(flag)
		flag.global_position = marks.world(i)
		ShapeKit.box(flag, Vector3(0.06, 1.2, 0.06), AutomationModels.material("dark"), Vector3(0.0, 0.6, 0.0))
		ShapeKit.box(flag, Vector3(0.45, 0.28, 0.03), ShapeKit.mat(UiStyle.config().green, 0.7), Vector3(0.24, 1.05, 0.0))
		AutomationModels.sign(flag, Vector3(0.0, 1.6, 0.0), UiStyle.config().green).text = "DIG HERE\nnext digger bear"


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
		if (role != WorkerService.Role.DIGGER and role != WorkerService.Role.HAULER) or not body.visible:
			body.global_position = at
		body.visible = true
		if role != WorkerService.Role.HAULER:
			bear.pose = PolarBear.Pose.STAND if unpaid or role == WorkerService.Role.IDLE else PolarBear.Pose.BUILD
			bear.carry(Color(0.8, 0.92, 1.0), false)
		else:
			_walk(i, body, 0.0)
		(_nodes[i]["sign"] as SignTag).text = "BEAR %d\n%s%s" % [i + 1, WorkerService.ROLE_NAMES[role], "\nUNPAID" if unpaid else ""]
	_update_board()


# Where a bear with `role` works (world), or INF to stand with the idle bears.
func _work_spot(index: int, role: int) -> Vector3:
	match role:
		WorkerService.Role.DIGGER:
			return _workers.dig_world(index)
		WorkerService.Role.HAULER:
			return _workers.drop_world(index)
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
	return {"body": body, "bear": bear, "sign": AutomationModels.sign(body, Vector3(0.0, 2.35, 0.0), UiStyle.config().green)}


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
		post.position = Vector3(x, 0.8, -0.09)  # behind the board, never over its text
		model.add_child(post)
	var panel: MeshInstance3D = MeshInstance3D.new()
	var panel_mesh: BoxMesh = BoxMesh.new()
	panel_mesh.size = Vector3(1.4, 0.8, 0.06)
	panel.mesh = panel_mesh
	panel.material_override = ShapeKit.mat(Color(0.1, 0.2, 0.32), 0.8)
	panel.position = Vector3(0.0, 1.25, 0.0)
	model.add_child(panel)
	_board_panel = panel
	_board_title = ShapeKit.label(model, "BEAR WORKERS", 40, panel.position)
	_board_sign = ShapeKit.label(model, "", 28, panel.position)
	_board_sign.modulate = UiStyle.config().white
	add_child(_board)
	_board.global_position = at


func _update_board() -> void:
	var locked: bool = not _workers.hire_unlocked()
	var needed: int = _workers.config.igloos_needed
	_board_sign.text = "%s\nwage %s a day each\nPress E for your bears" % [
		("build %d igloos in Bearville (%d/%d)" % [needed, mini(_workers.igloos_built(), needed), needed]) if locked else "next bear %s" % Format.money(_workers.next_cost()),
		Format.money(_workers.config.daily_fee)]
	UiStyle.fit_board_pair(_board_title, _board_sign, _board_panel)
	_board.prompt = "Press E to see your bears, hire more and give them jobs"
