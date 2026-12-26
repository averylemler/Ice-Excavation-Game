class_name MuseumBuilding
## Builds the walk-in museum's shell in museum space (MuseumLayout): floor,
## walls with a front door, the arch into the giant finds hall, roofs, ceiling
## lamps, the side-wall tables, signs, and the boardwalk out to the camp deck.
## Placeholder shapes; walls and tables are solid for players (layer WORLD).
## Pure builder: makes nodes under `parent`, holds no state, no game logic.

const STONE: Color = Color(0.86, 0.87, 0.9)
const ROOF: Color = Color(0.42, 0.5, 0.62)
const FLOOR: Color = Color(0.55, 0.42, 0.3)
const GIANT_FLOOR: Color = Color(0.4, 0.44, 0.52)
const WOOD: Color = Color(0.45, 0.31, 0.19)
const WALL: float = 0.3
const FOUNDATION: float = 0.3


## Builds everything. bridge_length: metres of boardwalk in front of the door
## (out to the camp deck; 0 = none).
static func build(parent: Node3D, config: MuseumConfig, layout: MuseumLayout, bridge_length: float) -> void:
	var stone: StandardMaterial3D = ShapeKit.mat(STONE, 0.7)
	var roof: StandardMaterial3D = ShapeKit.mat(ROOF, 0.8)
	var w: float = layout.hall_width
	var h: float = config.wall_height
	var main: float = layout.main_length
	var gw: float = layout.giant_width
	var gh: float = config.giant_wall_height
	var giant: float = layout.giant_length
	# Floors (on a foundation that lifts them to the deck's height).
	_solid_box(parent, Vector3(w + WALL * 2.0, FOUNDATION, main), ShapeKit.mat(FLOOR, 0.9),
			Vector3(0.0, -FOUNDATION * 0.5, -main * 0.5))
	_solid_box(parent, Vector3(gw + WALL * 2.0, FOUNDATION, giant), ShapeKit.mat(GIANT_FLOOR, 0.8),
			Vector3(0.0, -FOUNDATION * 0.5, -main - giant * 0.5))
	# Front wall with the door.
	var door: Vector2 = config.door_size
	var side_w: float = (w + WALL * 2.0 - door.x) * 0.5
	for s: float in [-1.0, 1.0]:
		_solid_box(parent, Vector3(side_w, h, WALL), stone, Vector3(s * (door.x + side_w) * 0.5, h * 0.5, -WALL * 0.5))
	_solid_box(parent, Vector3(door.x, h - door.y, WALL), stone, Vector3(0.0, door.y + (h - door.y) * 0.5, -WALL * 0.5))
	# Main hall side walls and roof.
	for s: float in [-1.0, 1.0]:
		_solid_box(parent, Vector3(WALL, h, main), stone, Vector3(s * (w + WALL) * 0.5, h * 0.5, -main * 0.5))
	ShapeKit.box(parent, Vector3(w + WALL * 2.0 + 0.4, 0.3, main + 0.4), roof, Vector3(0.0, h + 0.15, -main * 0.5))
	# Wall between the halls, with a tall arch.
	var arch: Vector2 = Vector2(minf(w - 2.0, 7.0), minf(h - 0.3, 4.0))
	var arch_side: float = (gw + WALL * 2.0 - arch.x) * 0.5
	for s: float in [-1.0, 1.0]:
		_solid_box(parent, Vector3(arch_side, gh, WALL), stone, Vector3(s * (arch.x + arch_side) * 0.5, gh * 0.5, -main))
	_solid_box(parent, Vector3(arch.x, gh - arch.y, WALL), stone, Vector3(0.0, arch.y + (gh - arch.y) * 0.5, -main))
	ShapeKit.label(parent, "GIANT FINDS HALL", 72, Vector3(0.0, arch.y + 0.5, -main + WALL * 0.5 + 0.02))
	# Giant finds hall walls, back wall and roof.
	for s: float in [-1.0, 1.0]:
		_solid_box(parent, Vector3(WALL, gh, giant), stone, Vector3(s * (gw + WALL) * 0.5, gh * 0.5, -main - giant * 0.5))
	_solid_box(parent, Vector3(gw + WALL * 2.0, gh, WALL), stone, Vector3(0.0, gh * 0.5, -main - giant - WALL * 0.5))
	ShapeKit.box(parent, Vector3(gw + WALL * 2.0 + 0.4, 0.4, giant + 0.4), roof, Vector3(0.0, gh + 0.2, -main - giant * 0.5))
	_facade(parent, config, w, stone, roof)
	_lights(parent, config, layout)
	_tables(parent, config, layout)
	if bridge_length > 0.0:
		_bridge(parent, config, bridge_length)


# Columns, a pediment and the name over the door.
static func _facade(parent: Node3D, config: MuseumConfig, w: float, stone: StandardMaterial3D,
		roof: StandardMaterial3D) -> void:
	var h: float = config.wall_height
	for i: int in 4:
		var x: float = lerpf(-w * 0.5 + 0.6, w * 0.5 - 0.6, float(i) / 3.0)
		if absf(x) < config.door_size.x * 0.5 + 0.4:
			continue
		ShapeKit.cylinder(parent, 0.2, 0.24, h, stone, Vector3(x, h * 0.5, 1.0))
		ShapeKit.box(parent, Vector3(0.6, 0.15, 0.6), stone, Vector3(x, 0.08, 1.0))
	ShapeKit.box(parent, Vector3(w + 1.0, 0.4, 1.6), stone, Vector3(0.0, h + 0.2, 0.6))
	var gable: PrismMesh = PrismMesh.new()  # the pediment over the columns
	gable.size = Vector3(w + 1.0, 1.3, 1.6)
	ShapeKit.add(parent, gable, roof, Vector3(0.0, h + 0.4 + 0.65, 0.6))
	var board: MeshInstance3D = ShapeKit.box(parent, Vector3(w * 0.55, 0.6, 0.06), ShapeKit.mat(ROOF.darkened(0.3), 0.8),
			Vector3(0.0, h - 0.45, 0.05))
	ShapeKit.board_label(parent, board, "OWL MUSEUM OF THE ICE", 72)
	ShapeKit.box(parent, Vector3(w + 1.0, 0.12, 1.6), stone, Vector3(0.0, 0.06, 0.6))  # front step


# Ceiling lamps in rows across both halls (no shadows: cheap).
static func _lights(parent: Node3D, config: MuseumConfig, layout: MuseumLayout) -> void:
	var z: float = config.light_every * 0.5
	while z < layout.main_length:
		_lamp_row(parent, layout.hall_width, config.wall_height - 0.3, -z, config.light_energy, config.light_every)
		z += config.light_every
	var giant_z: float = layout.main_length + config.giant_pitch * 0.5
	while giant_z < layout.total_length():
		_lamp_row(parent, layout.giant_width, config.giant_wall_height - 0.5, -giant_z, config.light_energy * 1.6,
				config.giant_pitch)
		giant_z += config.giant_pitch


# One lamp per `every` metres across a hall `width` wide.
static func _lamp_row(parent: Node3D, width: float, y: float, z: float, energy: float, every: float) -> void:
	var count: int = maxi(roundi(width / maxf(every * 1.6, 1.0)), 1)
	for i: int in count:
		var x: float = (i - (count - 1) * 0.5) * width / count
		_lamp(parent, Vector3(x, y, z), energy, maxf(width / count, every) * 1.6)


static func _lamp(parent: Node3D, at: Vector3, energy: float, reach: float) -> void:
	var light: OmniLight3D = OmniLight3D.new()
	light.position = at
	light.omni_range = reach
	light.light_energy = energy
	light.light_color = Color(1.0, 0.95, 0.85)
	light.shadow_enabled = false
	parent.add_child(light)
	ShapeKit.sphere(parent, Vector3.ONE * 0.3, ShapeKit.mat(Color(1.0, 0.95, 0.8), 0.3, 2.0), at)


# The display tables along the side walls (MuseumLayout.tables).
static func _tables(parent: Node3D, config: MuseumConfig, layout: MuseumLayout) -> void:
	var wood: StandardMaterial3D = ShapeKit.mat(WOOD, 0.75)
	var cloth: StandardMaterial3D = ShapeKit.mat(Color(0.18, 0.24, 0.38), 0.9)
	var s: Vector3 = config.table_size
	for table: Dictionary in layout.tables:
		var node: Node3D = Node3D.new()
		node.position = table["position"]  # long side along the hall (z)
		parent.add_child(node)
		ShapeKit.box(node, Vector3(s.x, 0.06, s.z), wood, Vector3(0.0, s.y - 0.03, 0.0))
		ShapeKit.box(node, Vector3(s.x + 0.04, 0.4, s.z + 0.04), cloth, Vector3(0.0, s.y - 0.24, 0.0))
		for x: float in [-s.x * 0.5 + 0.08, s.x * 0.5 - 0.08]:
			for z: float in [-s.z * 0.5 + 0.08, s.z * 0.5 - 0.08]:
				ShapeKit.box(node, Vector3(0.06, s.y, 0.06), wood, Vector3(x, s.y * 0.5, z))
		_solid(node, Vector3(s.x, s.y, s.z), Vector3(0.0, s.y * 0.5, 0.0))


# Boardwalk from the door out to the camp deck, with rope rails.
static func _bridge(parent: Node3D, config: MuseumConfig, length: float) -> void:
	var wood: StandardMaterial3D = ShapeKit.mat(WOOD, 0.85)
	var rope: StandardMaterial3D = ShapeKit.mat(Color(0.75, 0.62, 0.4), 0.9)
	var bw: float = config.bridge_width
	_solid_box(parent, Vector3(bw, 0.1, length + 0.4), wood, Vector3(0.0, -0.05, length * 0.5))
	for s: float in [-1.0, 1.0]:
		var x: float = s * (bw * 0.5 - 0.05)
		var post_z: float = 0.0
		while post_z <= length + 0.01:
			ShapeKit.box(parent, Vector3(0.08, 1.0, 0.08), wood, Vector3(x, 0.45, post_z))
			post_z += maxf(length / maxf(roundf(length / 2.5), 1.0), 0.5)
		ShapeKit.stick(parent, Vector3(x, 0.9, 0.0), Vector3(x, 0.9, length), 0.025, rope)
		_solid(parent, Vector3(0.1, 1.2, length), Vector3(x, 0.6, length * 0.5))  # no falling off the side


static func _solid_box(parent: Node3D, size: Vector3, material: Material, at: Vector3) -> void:
	var mi: MeshInstance3D = ShapeKit.box(parent, size, material, at)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if size.y < 0.5 else mi.cast_shadow
	_solid(parent, size, at)


static func _solid(parent: Node3D, size: Vector3, at: Vector3) -> void:
	var body: StaticBody3D = StaticBody3D.new()
	body.collision_layer = PhysicsLayers.WORLD
	body.collision_mask = 0
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.position = at
	body.set_meta(&"step_sound", &"step_wood")  # Footsteps
	body.add_child(shape)
	parent.add_child(body)
