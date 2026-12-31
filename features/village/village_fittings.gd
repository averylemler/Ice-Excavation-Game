class_name VillageFittings
extends Node3D
## What a tall building in Bearville has besides its ice: the clock on the
## clock tower (it shows the game's time), the beacons on the skyscrapers, and
## the stadium's goals, floodlights, ice hockey players and fans. Also its
## solid shapes to bump into. Shown once the building is finished. Cosmetic.
## Must NOT change game state.

const WOOD: Color = Color(0.45, 0.3, 0.18)
const RED: Color = Color(0.78, 0.16, 0.14)
const BEACON: Color = Color(0.7, 0.95, 1.0)
const RINK_ICE: Color = Color(0.86, 0.94, 0.98)
const FACE: Color = Color(1.0, 0.93, 0.75)
const FLOODLIGHT: Color = Color(0.9, 0.96, 1.0)
## The hockey players (many small shapes), and the fans and clock marks, are
## drawn up to this far away (m).
const SEE_BEARS: float = 45.0
const SEE_FAR: float = 90.0
## How far (radians) a bear lifts its arms while it works (PolarBear).
const ARM_REACH: float = 1.2
## Where fans stand on the stadium's steps: angle (degrees from the gate), step.
const FANS: Array[Vector2] = [Vector2(62, 1), Vector2(71, 3), Vector2(100, 2), Vector2(-66, 2),
		Vector2(-95, 1), Vector2(-104, 3), Vector2(150, 2), Vector2(-160, 1), Vector2(178, 3)]

## Which building they are for. Set before adding to the tree.
var kind: StringName = &""

var _hands: Array[Node3D] = []  # hour, minute, hour, ... one pair a clock face
var _face: StandardMaterial3D = null
var _bulbs: StandardMaterial3D = null
var _lamp: OmniLight3D = null
var _fans: Array[MultiMeshInstance3D] = []  # two groups that hop in turn
var _time: float = 0.0


# Made once in the tree, because a bear only gets its body there.
func _ready() -> void:
	set_process(kind == &"stadium")
	match kind:
		&"clock_tower":
			_add_clocks()
		&"skyscraper", &"crystal_tower", &"frost_spire":
			ShapeKit.sphere(self, Vector3.ONE * 0.55, ShapeKit.mat(BEACON, 0.2, 3.0), Vector3.UP * (VillageTall.HEIGHT[kind] + 0.1))
		&"stadium":
			_add_stadium()


## Sets the clock's hands (`hours` 0..24) and the lights for `darkness` (0 = day, 1 = night).
func show_time(darkness: float, hours: float) -> void:
	for i: int in _hands.size():
		_hands[i].rotation.z = -TAU * (hours / 12.0 if i % 2 == 0 else hours)
	if _face != null:
		_face.emission_energy_multiplier = lerpf(0.15, 1.1, darkness)
	if _bulbs != null:
		_bulbs.emission_energy_multiplier = lerpf(0.3, 4.0, darkness)
	if _lamp != null:
		_lamp.visible = darkness > 0.05
		_lamp.light_energy = 3.0 * darkness


## Adds the solid shapes of a building of kind `kind` to `body`.
static func add_shapes(body: StaticBody3D, kind: StringName) -> void:
	var high: float = VillageTall.HEIGHT[kind]
	if kind == &"stadium":
		_add_stadium_shapes(body)
	elif VillageTall.HALF.has(kind):
		var half: Vector2 = VillageTall.HALF[kind]
		_add_box(body, Vector3(half.x * 2.0 + 0.6, high, half.y * 2.0 + 0.6), Vector3.UP * high * 0.5, 0.0)
	else:
		var round_shape: CylinderShape3D = CylinderShape3D.new()
		round_shape.radius = VillageTall.FOOTPRINT[kind] - 0.3
		round_shape.height = high
		_add_shape(body, round_shape, Transform3D(Basis(), Vector3.UP * high * 0.5))


func _add_clocks() -> void:
	_face = ShapeKit.mat(FACE, 0.6, 0.15)
	var dark: StandardMaterial3D = ShapeKit.mat(Color(0.1, 0.1, 0.14), 0.7)
	var marks: Array[Transform3D] = []
	for side: int in 4:
		var clock: Node3D = Node3D.new()
		clock.name = "Clock"
		add_child(clock)
		var turn: Basis = Basis(Vector3.UP, side * PI * 0.5)
		clock.transform = Transform3D(turn, turn * Vector3(0.0, VillageTall.CLOCK_Y, VillageTall.HALF[&"clock_tower"].y + 0.44))
		var rim: MeshInstance3D = ShapeKit.cylinder(clock, 1.12, 1.12, 0.08, dark, Vector3.ZERO)
		rim.rotation.x = PI * 0.5
		var face: MeshInstance3D = ShapeKit.cylinder(clock, 1.0, 1.0, 0.1, _face, Vector3(0.0, 0.0, 0.02))
		face.rotation.x = PI * 0.5
		for h: int in 12:
			var mark: Basis = Basis(Vector3.BACK, -TAU * h / 12.0)
			marks.append(clock.transform * Transform3D(mark.scaled_local(Vector3(0.06, 0.18, 0.03)), mark * Vector3(0.0, 0.84, 0.08)))
		for long: float in [0.5, 0.78]:
			var hand: Node3D = Node3D.new()
			clock.add_child(hand)
			ShapeKit.box(hand, Vector3(0.11 if long < 0.6 else 0.07, long, 0.03), dark, Vector3(0.0, long * 0.45, 0.1))
			_hands.append(hand)
	var box: BoxMesh = BoxMesh.new()
	box.material = dark
	_add_many(box, marks)


func _add_stadium() -> void:
	var red: StandardMaterial3D = ShapeKit.mat(RED, 0.8)
	var wood: StandardMaterial3D = ShapeKit.mat(WOOD, 0.9)
	var rink: Vector2 = VillageTall.RINK
	var sheet: MeshInstance3D = ShapeKit.cylinder(self, 1.0, 1.0, 0.04, ShapeKit.mat(RINK_ICE, 0.1), Vector3(0.0, 0.08, 0.0))
	sheet.scale = Vector3(rink.x, 1.0, rink.y)
	ShapeKit.box(self, Vector3(0.12, 0.02, rink.y * 1.9), red, Vector3(0.0, 0.1, 0.0))  # the middle line
	for side: float in [-1.0, 1.0]:
		var goal: Vector3 = Vector3(side * (rink.x - 1.1), 0.08, 0.0)
		ShapeKit.box(self, Vector3(0.08, 0.02, 2.4), red, goal)
		for z: float in [-0.6, 0.6]:
			ShapeKit.box(self, Vector3(0.08, 0.9, 0.08), red, goal + Vector3(0.0, 0.45, z))
		ShapeKit.box(self, Vector3(0.08, 0.08, 1.28), red, goal + Vector3.UP * 0.9)
		_add_player(Vector3(side * 0.95, 0.08, side * 0.35), -side * PI * 0.5, wood)
	ShapeKit.cylinder(self, 0.1, 0.1, 0.06, ShapeKit.mat(Color(0.05, 0.05, 0.06), 0.6), Vector3(0.0, 0.12, 0.0))  # the puck
	var spots: Array[Array] = [[], []]
	for i: int in FANS.size():
		var fan: Vector2 = FANS[i]
		var angle: float = deg_to_rad(fan.x)
		var out: float = 0.75 + (fan.y - 0.5) * (VillageTall.STANDS_DEEP - 0.6) / VillageTall.STEPS
		var at: Vector3 = VillageTall.stadium_point(angle, out) + Vector3.UP * fan.y * VillageTall.STEP_HIGH
		spots[i % 2].append(Transform3D(Basis(Vector3.UP, atan2(-at.x, -at.z)).scaled(Vector3.ONE * 0.8), at))
	var fan_mesh: ArrayMesh = _fan_mesh()
	for row: Array in spots:
		var some: Array[Transform3D] = []
		some.assign(row)
		_fans.append(_add_many(fan_mesh, some))
	_bulbs = ShapeKit.mat(FLOODLIGHT, 0.3, 0.3)
	for degrees: float in [45.0, 135.0, -135.0, -45.0]:
		var foot: Vector3 = VillageTall.stadium_point(deg_to_rad(degrees), VillageTall.STANDS_DEEP + 0.4)
		ShapeKit.stick(self, foot + Vector3.UP * 4.4, foot + Vector3.UP * 8.0, 0.09, wood)
		var board: MeshInstance3D = ShapeKit.box(self, Vector3(1.5, 0.8, 0.12), _bulbs, foot + Vector3.UP * 8.2)
		board.rotation = Vector3(0.45, atan2(-foot.x, -foot.z), 0.0)
	var sign_at: Vector3 = VillageTall.stadium_point(0.0, VillageTall.STANDS_DEEP + 0.4) + Vector3(0.0, 5.7, 0.6)
	var sign_board: MeshInstance3D = ShapeKit.box(self, Vector3(5.0, 0.9, 0.1), wood, sign_at)
	sign_board.name = "Sign"
	ShapeKit.board_label(self, sign_board, "BEARVILLE STADIUM", 110)
	_lamp = OmniLight3D.new()
	_lamp.light_color = FLOODLIGHT
	_lamp.omni_range = 15.0
	_lamp.position = Vector3.UP * 7.0
	add_child(_lamp)


func _add_player(at: Vector3, facing: float, wood: Material) -> void:
	var bear: PolarBear = PolarBear.new()
	add_child(bear)
	bear.position = at
	bear.rotation.y = facing
	bear.pose = PolarBear.Pose.BUILD
	var stick: Node3D = Node3D.new()
	bear.arm().add_child(stick)
	stick.position = Vector3(0.0, -0.47, 0.02)
	stick.rotation.x = ARM_REACH  # upright again, however far the arm is lifted
	ShapeKit.stick(stick, Vector3(0.0, 0.2, -0.1), Vector3(0.0, -0.74, 0.4), 0.03, wood)
	ShapeKit.box(stick, Vector3(0.05, 0.1, 0.34), wood, Vector3(0.0, -0.75, 0.52))
	for shape: Node in bear.find_children("*", "MeshInstance3D", true, false):
		(shape as MeshInstance3D).visibility_range_end = SEE_BEARS  # many small shapes: only drawn from near
		(shape as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


# One bear waving a paw as a single mesh, so a whole crowd is cheap to draw.
func _fan_mesh() -> ArrayMesh:
	var bear: PolarBear = PolarBear.new()
	add_child(bear)
	bear.arm().rotation = Vector3(0.0, 0.0, 2.5)
	var tools: Dictionary[Material, SurfaceTool] = {}
	var parts: Array[Node] = bear.find_children("*", "MeshInstance3D", true, false)
	for node: Node in parts:
		var part: MeshInstance3D = node as MeshInstance3D
		if not part.visible:
			continue  # the ice block it could carry
		var at: Transform3D = part.transform
		var up: Node3D = part.get_parent_node_3d()
		while up != bear:
			at = up.transform * at
			up = up.get_parent_node_3d()
		var look: Material = part.get_active_material(0)
		if not tools.has(look):
			tools[look] = SurfaceTool.new()
		tools[look].append_from(part.mesh, 0, at)
	var mesh: ArrayMesh = ArrayMesh.new()
	for look: Material in tools:
		tools[look].set_material(look)
		tools[look].commit(mesh)
	bear.queue_free()
	bear.visible = false
	return mesh


# Many copies of `mesh` drawn at once, only from near.
func _add_many(mesh: Mesh, at: Array[Transform3D]) -> MultiMeshInstance3D:
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = at.size()
	for i: int in at.size():
		mm.set_instance_transform(i, at[i])
	var view: MultiMeshInstance3D = MultiMeshInstance3D.new()
	view.multimesh = mm
	view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	view.visibility_range_end = SEE_FAR
	add_child(view)
	return view


# The fans hop, one half of them after the other.
func _process(delta: float) -> void:
	_time += delta
	for i: int in _fans.size():
		_fans[i].position.y = maxf(sin(_time * 7.0 + i * PI), 0.0) * 0.12


# The stands are steps, so they are walls all round with the gate left open,
# and players can walk in onto the ice.
static func _add_stadium_shapes(body: StaticBody3D) -> void:
	var sides: int = VillageTall.STADIUM_SIDES
	for j: int in sides:
		var from: float = TAU * j / sides
		var to: float = TAU * (j + 1) / sides
		if VillageTall.in_gate((from + to) * 0.5):
			continue
		var a: Vector3 = VillageTall.stadium_point(from, VillageTall.STANDS_DEEP * 0.5 + 0.3)
		var b: Vector3 = VillageTall.stadium_point(to, VillageTall.STANDS_DEEP * 0.5 + 0.3)
		var wide: float = VillageTall.stadium_point(from, 4.0).distance_to(VillageTall.stadium_point(to, 4.0))
		_add_box(body, Vector3(wide, 5.0, VillageTall.STANDS_DEEP + 0.7), (a + b) * 0.5 + Vector3.UP * 2.5,
				atan2(-(b.z - a.z), b.x - a.x))


static func _add_box(body: StaticBody3D, size: Vector3, at: Vector3, turn: float) -> void:
	var box: BoxShape3D = BoxShape3D.new()
	box.size = size
	_add_shape(body, box, Transform3D(Basis(Vector3.UP, turn), at))


static func _add_shape(body: StaticBody3D, solid: Shape3D, at: Transform3D) -> void:
	var shape: CollisionShape3D = CollisionShape3D.new()
	shape.shape = solid
	shape.transform = at
	body.add_child(shape)
