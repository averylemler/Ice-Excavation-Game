class_name MuseumBuilding
## Builds the walk-in museum: a grand European crescent made of ice (Avery:
## arched windows, high ceilings, a chandelier in the middle; "curves around
## the edge of the pit"). The halls are planned straight (hall space,
## MuseumLayout) and bent along the pit's edge by a HallBend into museum space
## (door at the origin, +z toward the camp). Puts the pieces together: the
## entrance hall and front (MuseumEntrance), two vaulted halls (HallShell) with
## round ends (HallEnd), the arch between them, the floor, the chandelier and
## wall lamps (IceChandelier), the tables, what players bump into
## (MuseumSolids), and the boardwalk out to the camp deck.
## Pure builder: makes nodes under `parent`, holds no state, no game logic.

const WOOD: Color = Color(0.45, 0.31, 0.19)
const FOUNDATION: float = 0.3


## Builds everything. bridge_length: metres of boardwalk in front of the door
## (out to the camp deck; 0 = none). Returns the lamps and how bright each is
## at night (MuseumLight dims them by day).
static func build(parent: Node3D, config: MuseumConfig, layout: MuseumLayout, bend: HallBend, stands: MuseumStands,
		bridge_length: float) -> Dictionary[OmniLight3D, float]:
	var main: HallShell.Hall = main_hall(config, layout)
	var giant: HallShell.Hall = giant_hall(config, layout)
	var sheets: ArchedWall.Sheets = ArchedWall.Sheets.new()
	MuseumEntrance.build(parent, sheets, config, main, bend)
	sheets.bend_with(bend)
	HallShell.build(sheets, main)
	HallShell.build(sheets, giant)
	_between(parent, sheets, config, main, giant, bend)
	_floor(sheets.ice, main, giant)
	HallEnd.build(sheets, main, near_end(bend))
	HallEnd.build(sheets, giant, far_end(giant, bend))
	sheets.ice.show(parent, "Ice", config.ice_material)
	sheets.trim.show(parent, "Trim", config.ice_material, false)
	sheets.pane.show(parent, "Windows", config.pane_material, false)
	var shafts: MeshInstance3D = sheets.shaft.show(parent, "Sunlight", config.shaft_material, false)
	shafts.extra_cull_margin = 16.0  # the shader pushes the shafts into the hall
	_walls_to_bump(parent, config, main, giant, bend)
	for table: Dictionary in layout.tables:
		var node: Node3D = _pivot(parent, bend.stand(table["position"] as Vector3))  # long side along the hall
		stands.show(node, MuseumLayout.Kind.TABLE)
		_solid(node, config.table_size, Vector3(0.0, config.table_size.y * 0.5, 0.0))
	if bridge_length > 0.0:
		_bridge(parent, config, bridge_length)
	return _lamps(parent, config, main, giant, bend)


## Where the main hall's round end starts, and the giant finds hall's.
static func near_end(bend: HallBend) -> Transform3D:
	return bend.frame(0.0) * Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO)


static func far_end(giant: HallShell.Hall, bend: HallBend) -> Transform3D:
	return bend.frame(-giant.start - giant.length)


## The main hall's measures for this layout.
static func main_hall(config: MuseumConfig, layout: MuseumLayout) -> HallShell.Hall:
	var hall: HallShell.Hall = HallShell.Hall.new()
	hall.length = layout.main_length
	hall.width = layout.hall_width
	hall.height = config.wall_height
	hall.rise = config.vault_rise
	hall.thickness = config.wall_thickness
	hall.bay = config.bay_length
	hall.window_half = config.window_half
	hall.window_sill = config.window_sill
	hall.window_spring = config.window_spring
	hall.door_half = config.arch_half
	hall.door_spring = config.arch_spring
	return hall


## The giant finds hall's measures for this layout.
static func giant_hall(config: MuseumConfig, layout: MuseumLayout) -> HallShell.Hall:
	var hall: HallShell.Hall = HallShell.Hall.new()
	hall.start = layout.main_length
	hall.length = layout.giant_length
	hall.width = layout.giant_width
	hall.height = config.giant_wall_height
	hall.rise = config.giant_vault_rise
	hall.thickness = config.wall_thickness
	hall.bay = config.giant_bay_length
	hall.window_half = config.giant_window_half
	hall.window_sill = config.window_sill
	hall.window_spring = config.giant_window_spring
	return hall


# Half width of the arch between the halls, and where its curve starts.
static func _arch(main: HallShell.Hall) -> Vector2:
	var half: float = minf(main.width * 0.5 - 1.6, 4.0)
	return Vector2(half, maxf(main.height + main.rise - half - 3.0, 2.6))


# The wall between the halls with its tall arch and the hall's name.
static func _between(parent: Node3D, sheets: ArchedWall.Sheets, config: MuseumConfig, main: HallShell.Hall,
		giant: HallShell.Hall, bend: HallBend) -> void:
	var edge: float = giant.width * 0.5 + giant.thickness
	var arch: Vector2 = _arch(main)
	var wall: ArchedWall = ArchedWall.new(sheets, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, -giant.start + giant.thickness * 0.5)),
			giant.thickness)
	wall.open(0.0, arch.x, 0.0, arch.y)
	wall.build(-edge, edge, giant.roof_y, true)
	wall.trim(0, 0.5, 0.16)
	var z: float = -giant.start + giant.thickness * 0.5
	for side: float in [-1.0, 1.0]:
		MuseumFacade.column(sheets.ice, Vector3(side * (arch.x + 0.75), 0.0, z + 0.5), 0.3, arch.y)
	var place: Node3D = _pivot(parent, bend.frame(z + 0.12))
	var sign: MeshInstance3D = ShapeKit.box(place, Vector3(4.4, 0.7, 0.06), config.sign_material,
			Vector3(0.0, arch.y + arch.x + 1.35, 0.0))
	ShapeKit.board_label(place, sign, "GIANT FINDS HALL", 96, 0.005)


static func _floor(ice: HallMesh, main: HallShell.Hall, giant: HallShell.Hall) -> void:
	for hall: HallShell.Hall in [main, giant]:
		var w: float = hall.width * 0.5 + hall.thickness
		var from: float = -hall.start
		var to: float = from - hall.length
		ice.paint(ArchedWall.TRIM, HallMesh.TILES)
		ice.quad(Vector3(-w, 0.0, from), Vector3(w, 0.0, from), Vector3(w, 0.0, to), Vector3(-w, 0.0, to), Vector3.UP)
		ice.paint(ArchedWall.DEEP)  # the foundation showing under the walls
		for side: float in [-1.0, 1.0]:
			ice.quad(Vector3(side * w, 0.0, from), Vector3(side * w, 0.0, to), Vector3(side * w, -FOUNDATION, to),
					Vector3(side * w, -FOUNDATION, from), Vector3.RIGHT * side)


# Plain shapes behind the looks: floors, walls with the doorways left open,
# and the columns.
static func _walls_to_bump(parent: Node3D, config: MuseumConfig, main: HallShell.Hall, giant: HallShell.Hall, bend: HallBend) -> void:
	var t: float = config.wall_thickness
	MuseumSolids.hall(parent, main, bend)
	MuseumSolids.hall(parent, giant, bend)
	MuseumSolids.round_end(parent, main, near_end(bend))
	MuseumSolids.round_end(parent, giant, far_end(giant, bend))
	var wide: float = config.entrance_width
	var deep: float = MuseumFacade.PORTICO + 0.55
	var long: float = config.entrance_length + 0.3
	_solid(parent, Vector3(wide, FOUNDATION, deep), Vector3(0.0, -FOUNDATION * 0.5 - 0.01, deep * 0.5))
	_solid(parent, Vector3(wide, FOUNDATION, long), Vector3(0.0, -FOUNDATION * 0.5, -long * 0.5))
	_doorway(parent, wide, main.height, config.door_size, t, -t * 0.5)
	var arch: Vector2 = _arch(main)
	var between: Node3D = _pivot(parent, bend.frame(-giant.start))
	_doorway(between, giant.width + t * 2.0, giant.height, Vector2(arch.x * 2.0, arch.y), t, 0.0)
	for side: float in [-1.0, 1.0]:
		_solid(parent, Vector3(t, main.height, long), Vector3(side * (wide - t) * 0.5, main.height * 0.5, -long * 0.5))
		for x: float in MuseumFacade.COLUMN_X:
			_solid(parent, Vector3(0.6, 3.0, 0.6), Vector3(side * x, 1.5, MuseumFacade.PORTICO))
		_solid(between, Vector3(0.6, 3.0, 0.6), Vector3(side * (arch.x + 0.75), 1.5, t * 0.5 + 0.5))


static func _doorway(parent: Node3D, wide: float, high: float, door: Vector2, thick: float, z: float) -> void:
	var side_w: float = (wide - door.x) * 0.5
	for side: float in [-1.0, 1.0]:
		_solid(parent, Vector3(side_w, high, thick), Vector3(side * (door.x + side_w) * 0.5, high * 0.5, z))
	_solid(parent, Vector3(door.x, high - door.y, thick), Vector3(0.0, door.y + (high - door.y) * 0.5, z))


# The chandelier in the middle of the main hall, a crystal lamp on every
# second pilaster, plus soft lights (no shadows: cheap) in the entrance hall,
# in both wings and all along the giants' hall, so finds are lit from the front.
static func _lamps(parent: Node3D, config: MuseumConfig, main: HallShell.Hall, giant: HallShell.Hall,
		bend: HallBend) -> Dictionary[OmniLight3D, float]:
	var lamps: Dictionary[OmniLight3D, float] = {}
	var crown: float = main.height + main.rise - 0.15
	var hook: Node3D = _pivot(parent, bend.stand(Vector3(0.0, crown, -main.length * 0.5)))
	var great: OmniLight3D = IceChandelier.hang(hook, Vector3.ZERO, config.chandelier_width,
			crown - config.chandelier_clearance, config.crystal_material, config.flame_material)
	great.omni_range = config.chandelier_reach
	lamps[great] = config.chandelier_energy
	var cut: HallMesh = HallMesh.new()
	var fire: HallMesh = HallMesh.new()
	var ends: Array[HallShell.Hall] = [HallEnd.wall_of(main), HallEnd.wall_of(giant)]
	var bends: Array[HallBend] = [bend, bend, HallBend.round_end(near_end(bend), main.width * 0.5),
			HallBend.round_end(far_end(giant, bend), giant.width * 0.5)]
	var halls: Array[HallShell.Hall] = [main, giant, ends[0], ends[1]]
	for h: int in 4:
		var hall: HallShell.Hall = halls[h]
		var strong: float = 1.0 if h % 2 == 0 else 1.6
		cut.bend = bends[h]
		fire.bend = bends[h]
		for i: int in range(1, hall.bays(), 2):
			for side: float in [-1.0, 1.0] if h < 2 else [1.0]:
				var at: Vector3 = Vector3(side * (hall.width * 0.5 - 0.36), config.lamp_height, -hall.start - i * hall.bay_length())
				var lamp: OmniLight3D = IceChandelier.sconce(parent, cut, fire, at, Vector3.LEFT * side)
				lamp.position = bends[h].bent(lamp.position)
				lamp.omni_range = config.lamp_reach * strong
				lamps[lamp] = config.lamp_energy * strong
	cut.bend = null
	fire.bend = null
	for side: float in [-1.0, 1.0]:
		var at: Vector3 = Vector3(side * (config.entrance_width * 0.5 - config.wall_thickness - 0.1), config.lamp_height, -1.2)
		var lamp: OmniLight3D = IceChandelier.sconce(parent, cut, fire, at, Vector3.LEFT * side)
		lamp.omni_range = config.lamp_reach
		lamps[lamp] = config.lamp_energy
	var fills: Array[float] = [-main.length * 0.27, -main.length * 0.73, -giant.start - 1.0]
	for i: int in ceili(giant.length / config.giant_light_every) - 1:  # a long giants' hall needs more
		fills.append(-giant.start - 1.0 - (i + 1) * config.giant_light_every)
	for z: float in fills:
		var fill: OmniLight3D = OmniLight3D.new()
		fill.position = bend.bent(Vector3(0.0, main.height * 0.95, z))
		fill.omni_range = config.front_light_reach
		fill.omni_attenuation = 0.6
		fill.light_specular = 0.1
		parent.add_child(fill)
		lamps[fill] = config.front_light_energy
	cut.show(parent, "LampCrystals", config.crystal_material, false)
	fire.show(parent, "LampFlames", config.flame_material, false)
	return lamps


# Boardwalk from the door out to the camp deck, with rope rails.
static func _bridge(parent: Node3D, config: MuseumConfig, length: float) -> void:
	var wood: StandardMaterial3D = ShapeKit.mat(WOOD, 0.85)
	var rope: StandardMaterial3D = ShapeKit.mat(Color(0.75, 0.62, 0.4), 0.9)
	var bw: float = config.bridge_width
	_solid_box(parent, Vector3(bw, 0.1, length + 0.2), wood, Vector3(0.0, -0.05, length * 0.5 + 0.1))
	for s: float in [-1.0, 1.0]:
		var x: float = s * (bw * 0.5 - 0.05)
		var post_z: float = 0.0
		while post_z <= length + 0.01:
			ShapeKit.box(parent, Vector3(0.08, 1.0, 0.08), wood, Vector3(x, 0.45, post_z))
			post_z += maxf(length / maxf(roundf(length / 2.5), 1.0), 0.5)
		ShapeKit.stick(parent, Vector3(x, 0.9, 0.0), Vector3(x, 0.9, length), 0.025, rope)
		_solid(parent, Vector3(0.1, 1.2, length), Vector3(x, 0.6, length * 0.5))  # no falling off the side


static func _pivot(parent: Node3D, at: Transform3D) -> Node3D:
	var node: Node3D = Node3D.new()
	node.transform = at
	parent.add_child(node)
	return node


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
