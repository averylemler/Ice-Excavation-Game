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
const OUTFITS: Array[Color] = [Color(1.0, 0.55, 0.1), Color(0.95, 0.85, 0.15), Color(0.2, 0.5, 0.95), Color(0.25, 0.75, 0.35)]

var _workers: WorkerService = null
var _hopper: HopperService = null
var _conveyor: ConveyorService = null
var _robots: RobotService = null
var _nodes: Array[Dictionary] = []  # {"body": Interactable, "bear": PolarBear, "sign": SignTag}
var _board: WorkerBoard = WorkerBoard.new()
var _walked: Array[float] = []  # seconds into each bear's trip (or rest after it), on this PC
var _dug_walk: Array[float] = []  # seconds into each digger's walk, on this PC
var _hop: float = 0.0
var _marks: Node3D = Node3D.new()


## Connects to the services and builds the job board at `board_at` (world).
func bind(workers: WorkerService, robots: RobotService, hopper: HopperService, conveyor: ConveyorService,
		board_at: Vector3) -> void:
	_workers = workers
	_robots = robots
	_hopper = hopper
	_conveyor = conveyor
	add_child(_board)
	_board.build(workers)
	_board.global_position = board_at
	workers.bears_changed.connect(_refresh)
	workers.haulers.trips_changed.connect(_on_trips_changed)
	workers.diggers.jobs_changed.connect(_on_jobs_changed)
	workers.marks.marks_changed.connect(_show_marks)
	_marks.name = "DigMarks"
	add_child(_marks)
	workers.artist.sculptures_changed.connect(_refresh)
	hopper.hopper_changed.connect(_refresh)
	conveyor.line_changed.connect(_refresh)
	_board.interacted.connect(board_used.emit)
	_refresh()
	_show_marks()


## The job board (tests, screenshots).
func board() -> Interactable:
	return _board


## Bear `index`'s body (tests, screenshots).
func bear_body(index: int) -> Node3D:
	return _nodes[index]["body"] if index < _nodes.size() else null


func _process(delta: float) -> void:
	_hop += delta
	for i: int in mini(_nodes.size(), _workers.bears.size()):
		var role: int = _workers.bears[i]["role"]
		var body: Interactable = _nodes[i]["body"]
		if role == WorkerService.Role.DIGGER:
			_dig(i, body, delta)
		elif role == WorkerService.Role.HAULER:
			_walk(i, body, delta)


# Digger `index`: walks its path, waves at camp (jumping) after digging out
# a find, or works at the bottom of its shaft or bore.
func _dig(index: int, body: Interactable, delta: float) -> void:
	var bear: PolarBear = _nodes[index]["bear"]
	var now: Dictionary = _workers.diggers.job(index)
	var unpaid: bool = _workers.bears[index]["unpaid"]
	var phase: int = now["phase"] if not now.is_empty() else -1
	body.prompt = "Press E: show me what you found\nRight-click: give this bear a job" \
		if phase == WorkerDiggers.Phase.WAVE else "Right-click: give this bear a job"
	var walk: Dictionary = now.get("walk", {})
	if not walk.is_empty():
		_dug_walk.resize(_nodes.size())
		if not unpaid:
			_dug_walk[index] += delta
		var pose: Array = WorkerHaul.walk_pose(_workers.config, walk, _dug_walk[index])
		var at: Vector3 = pose[0]
		var toward: Vector3 = pose[1]
		body.global_position = at
		if not (pose[2] as bool) and Vector2(toward.x - at.x, toward.z - at.z).length() > 0.05:
			bear.face(toward - at)
		bear.pose = PolarBear.Pose.STAND if unpaid else PolarBear.Pose.WALK
		return
	if phase == WorkerDiggers.Phase.WAVE:
		var spot: Vector3 = _workers.diggers.camp_spot(index)
		body.global_position = spot + Vector3(0.0, absf(sin(_hop * 6.0)) * 0.35, 0.0)
		bear.face(-spot)  # toward the middle of the camp (the world origin)
		bear.pose = PolarBear.Pose.HANG  # arms up: waving
		return
	var target: Vector3 = _workers.diggers.work_world(index) if not now.is_empty() else _workers.dig_world(index)
	if target == Vector3.INF:
		target = _workers.dig_world(index)
	if Vector2(body.global_position.x - target.x, body.global_position.z - target.z).length() > 0.5:
		body.global_position = target
	body.global_position = Vector3(target.x, move_toward(body.global_position.y, target.y, SINK_SPEED * delta), target.z)
	bear.pose = PolarBear.Pose.STAND if unpaid or phase == WorkerDiggers.Phase.WAIT else PolarBear.Pose.BUILD


func _on_jobs_changed() -> void:
	_dug_walk.resize(_workers.diggers.jobs.size())
	for i: int in _dug_walk.size():
		var walk: Dictionary = _workers.diggers.job(i).get("walk", {})
		_dug_walk[i] = walk["t"] if not walk.is_empty() else 0.0


# Moves hauler `index` along its trip, or to where it waits for the next one.
func _walk(index: int, body: Node3D, delta: float) -> void:
	var trip: Dictionary = _workers.haulers.trip(index)
	var bear: PolarBear = _nodes[index]["bear"]
	var unpaid: bool = _workers.bears[index]["unpaid"]
	_walked.resize(_nodes.size())
	if not unpaid:
		_walked[index] += delta
	if trip.is_empty():
		_rest(index, body, unpaid)
		return
	var pose: Array = WorkerHaul.trip_pose(_workers.config, trip, _walked[index])
	var at: Vector3 = pose[0]
	var toward: Vector3 = pose[1]
	var climbing: bool = pose[2]
	body.global_position = at
	if not climbing and Vector2(toward.x - at.x, toward.z - at.z).length() > 0.05:
		bear.face(toward - at)
	var leg: int = WorkerHaul.leg_at(_workers.config, trip, _walked[index])
	var still: bool = unpaid or leg == WorkerHaul.Leg.PICK_UP or leg == WorkerHaul.Leg.DONE
	bear.pose = PolarBear.Pose.STAND if still else PolarBear.Pose.WALK
	var carry: float = trip["carry"]
	bear.carry(Color(0.8, 0.92, 1.0), carry > 0.01)


# Hauler `index` between trips: strolls from where it handed its ice in to
# its waiting spot (BUGS B-047), then turns back to face the drop-off.
func _rest(index: int, body: Node3D, unpaid: bool) -> void:
	var rest: Dictionary = _workers.haulers.rest(index)
	var bear: PolarBear = _nodes[index]["bear"]
	var to: Vector3 = rest["to"]
	body.global_position = WorkerHaul.rest_at(_workers.config, rest, _walked[index])
	var walking: bool = body.global_position.distance_to(to) > 0.02
	bear.pose = PolarBear.Pose.WALK if walking and not unpaid else PolarBear.Pose.STAND
	bear.carry(Color(0.8, 0.92, 1.0), false)
	var drop: Vector3 = rest["drop"]
	if walking:
		bear.face(to - body.global_position)
	elif drop != Vector3.INF:
		bear.face(drop - body.global_position)


func _on_trips_changed() -> void:
	_walked.resize(_workers.haulers.trips.size())
	for i: int in _walked.size():
		var trip: Dictionary = _workers.haulers.trip(i)
		_walked[i] = trip["t"] if not trip.is_empty() else _workers.haulers.rest(i)["t"]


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
		if role == WorkerService.Role.OPERATOR and _conveyor.compactor_placed:
			bear.face(_conveyor.compactor_pos - at)  # looks at the machine it runs
		_dress(_nodes[i], role == WorkerService.Role.ARTIST)
		if role == WorkerService.Role.ARTIST and _workers.artist.stand_world() != Vector3.INF:
			bear.face(_workers.artist.block_world() - at)
			if _workers.artist.carving.is_empty():
				bear.pose = PolarBear.Pose.STAND  # waiting for clear ice
		(_nodes[i]["sign"] as SignTag).text = "BEAR %d\n%s%s" % [i + 1, WorkerService.ROLE_NAMES[role], "\nUNPAID" if unpaid else ""]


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
		WorkerService.Role.ARTIST:
			return _workers.artist.stand_world()
	return Vector3.INF


func _make_bear(index: int) -> Dictionary:
	var body: Interactable = Interactable.new()
	body.name = "Bear%d" % (index + 1)
	body.set_meta(&"bear_index", index)
	body.prompt = "Right-click: give this bear a job"
	body.interacted.connect(func() -> void: _on_bear_used(index))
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
	return {"body": body, "crew": [hat, vest], "artist": _artist_outfit(bear), "bear": bear, "sign": AutomationModels.sign(body, Vector3(0.0, 2.35, 0.0), UiStyle.config().green)}


# The artist's beret, paint-spotted smock and chisel (hidden on other bears).
func _artist_outfit(bear: PolarBear) -> Array[MeshInstance3D]:
	var red: StandardMaterial3D = ShapeKit.mat(Color(0.75, 0.15, 0.2), 0.9)
	var beret: MeshInstance3D = ShapeKit.sphere(bear, Vector3(0.58, 0.16, 0.54), red, Vector3(0.07, 1.67, 0.0))
	beret.rotation.z = -0.25
	var parts: Array[MeshInstance3D] = [beret, ShapeKit.sphere(bear, Vector3.ONE * 0.07, red, Vector3(0.09, 1.77, 0.0)),
		ShapeKit.box(bear, Vector3(0.66, 0.6, 0.56), ShapeKit.mat(Color(0.93, 0.9, 0.82), 0.95), Vector3(0.0, 0.85, 0.03)),
		ShapeKit.stick(bear, Vector3(0.42, 0.75, 0.3), Vector3(0.42, 1.1, 0.45), 0.03, AutomationModels.material("metal"))]
	var paints: Array[Color] = [Color(0.2, 0.6, 0.95), Color(0.95, 0.6, 0.2), Color(0.35, 0.75, 0.4)]
	for i: int in paints.size():
		parts.append(ShapeKit.sphere(bear, Vector3(0.1, 0.1, 0.03), ShapeKit.mat(paints[i]), Vector3(-0.17 + i * 0.16, 0.75 + (i % 2) * 0.18, 0.315)))
	return parts


# Work clothes, or the artist's.
func _dress(nodes: Dictionary, artist: bool) -> void:
	for part: MeshInstance3D in nodes["crew"]:
		part.visible = not artist
	for part: MeshInstance3D in nodes["artist"]:
		part.visible = artist


# E on a bear: a digger waving at camp leads the way to its find.
func _on_bear_used(index: int) -> void:
	var now: Dictionary = _workers.diggers.job(index)
	if not now.is_empty() and (now["phase"] as int) == WorkerDiggers.Phase.WAVE:
		_workers.diggers.request_guide(index)
