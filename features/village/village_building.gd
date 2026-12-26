class_name VillageBuilding
extends Node3D
## One building in Bearville: its ice blocks in the colour of the ice it was
## made of, with timber, snow, windows and icicles (VillageLayer each), its
## lights and fittings, a solid shape to bump into, and (sometimes) a bear
## family out front. Built up block by block with set_progress(); a building
## can stand partly built for a while (the bear adds to it with every sale).
## Cosmetic. Must NOT change game state.

## The last block went on (also for buildings shown finished at once).
signal finished()

const ICE: Shader = preload("res://features/village/look/village_ice.gdshader")
const WOOD: Shader = preload("res://features/village/look/village_wood.gdshader")
const SNOW: Shader = preload("res://features/village/look/village_snow.gdshader")
const WINDOW: Shader = preload("res://features/village/look/window_pane.gdshader")
const PICTURES: Dictionary[StringName, Texture2D] = {
	&"ice": preload("res://assets/village/surfaces/ice.png"),
	&"ice_normal": preload("res://assets/village/surfaces/ice_normal.png"),
	&"wood": preload("res://assets/village/surfaces/wood.png"),
	&"wood_normal": preload("res://assets/village/surfaces/wood_normal.png"),
	&"snow": preload("res://assets/village/surfaces/snow.png")}
## How much lamplight shines through the walls at night (none if not listed).
const INNER_LIGHT: Dictionary[StringName, float] = {&"igloo": 0.75, &"big_igloo": 0.7, &"great_hall": 0.6,
		&"ice_house": 0.3, &"lodge": 0.3, &"ice_tower": 0.35, &"tower": 0.35}

static var _shared: Dictionary[StringName, Material] = {}

var kind: StringName = &"igloo"
var grade: int = 0
## Share of the blocks shown (0..1).
var progress: float = 0.0

var _ice: VillageLayer = VillageLayer.new()
var _trim: Array[VillageLayer] = []
var _count: int = 0
var _ice_look: ShaderMaterial = _look(ICE, [&"ice", &"ice_normal", &"snow"])
var _glass: ShaderMaterial = null
var _family: Node3D = null
var _lights: VillageLights = VillageLights.new()
var _fittings: VillageFittings = null


## Makes the building for `p_kind` in `color`. glow > 0 makes its ice shine a bit.
func setup(p_kind: StringName, p_grade: int, color: Color, glow: float) -> void:
	kind = p_kind
	var parts: VillageParts = VillageBuildings.parts(kind)
	_count = parts.blocks.size()
	_ice_look.set_shader_parameter(&"inner_light", INNER_LIGHT.get(kind, 0.0))
	if kind == &"town_square":  # swept clean
		_ice_look.set_shader_parameter(&"drift", 0.0)
		_ice_look.set_shader_parameter(&"snow_top", 0.3)
	_ice.name = "Ice"
	_ice.setup(parts.blocks, parts.blocks, VillageBlockMesh.near(), VillageBlockMesh.far(), _ice_look)
	add_child(_ice)
	_add_trim("Timber", parts.timber, parts, VillageBlockMesh.near(), VillageBlockMesh.far(), _keep(&"wood"), true)
	_add_trim("Snow", parts.snow, parts, VillageBlockMesh.pillow(), VillageBlockMesh.far(), _keep(&"snow"), false)
	_add_trim("Icicles", parts.icicles, parts, VillageBlockMesh.icicle(), null, _keep(&"icicle"), false)
	if not parts.panes.is_empty():
		_glass = _look(WINDOW, [&"ice"])
		var pane: BoxMesh = BoxMesh.new()
		_add_trim("Windows", parts.panes, parts, pane, pane, _glass, false)
	_add_extras(parts)
	_add_body()
	set_ice(p_grade, color, glow)


## Recolours the building for `p_grade` ice (a partly built building takes
## the colour of the deepest ice sold for it so far).
func set_ice(p_grade: int, color: Color, glow: float) -> void:
	grade = p_grade
	_ice_look.set_shader_parameter(&"albedo", color)
	_ice_look.set_shader_parameter(&"glow", glow)


## Shows the first `fraction` of the blocks (0 = nothing yet, 1 = finished).
func set_progress(fraction: float) -> void:
	var was_done: bool = progress >= 1.0
	progress = clampf(fraction, 0.0, 1.0)
	var done: bool = progress >= 1.0
	_ice.show_first(blocks_at(progress))
	for layer: VillageLayer in _trim:
		layer.show_up_to(blocks_at(progress) if progress > 0.0 else -1)
	for child: Node in get_children():
		if child.name == &"Extras":
			(child as Node3D).visible = done
		if child is StaticBody3D:
			(child as StaticBody3D).collision_layer = PhysicsLayers.WORLD if done else 0
	if _family != null:
		_family.visible = done
	if done and not was_done:
		finished.emit()


## Puts a little bear family (a parent and a cub) beside the door.
func add_family(seed_value: int, model: PackedScene = null, model_scale: float = 1.0) -> void:
	_family = Node3D.new()
	_family.name = "Family"
	var r: float = VillageBuildings.footprint(kind)
	_family.position = Vector3(r * 0.75 * (1.0 if seed_value % 2 == 0 else -1.0), 0.0, r + 0.5)
	add_child(_family)
	var parent: PolarBear = PolarBear.new()
	parent.model = model
	parent.model_scale = model_scale
	parent.scale = Vector3.ONE * 0.85
	_family.add_child(parent)
	var cub: PolarBear = PolarBear.new()
	cub.model = model
	cub.model_scale = model_scale
	cub.scale = Vector3.ONE * 0.45
	cub.position = Vector3(0.55, 0.0, 0.25)
	cub.rotation.y = -0.6
	_family.add_child(cub)


## Lights the windows and lanterns for `darkness` (0 = day, 1 = night) and
## sets the clock to `hours` (0..24), if it has any.
func show_time(darkness: float, hours: float) -> void:
	_ice_look.set_shader_parameter(&"night", darkness)
	if _glass != null:
		_glass.set_shader_parameter(&"night", darkness)
	_lights.show_time(darkness)
	if _fittings != null:
		_fittings.show_time(darkness, hours)


## Number of blocks in the finished building (tests, debug).
func block_count() -> int:
	return _count


## Blocks shown when `fraction` of the building is up (the last block only
## when it is finished).
func blocks_at(fraction: float) -> int:
	if fraction >= 1.0:
		return _count
	return clampi(floori(fraction * _count), 0, _count - 1)


## Blocks shown now.
func blocks_shown() -> int:
	return _ice.close_up.multimesh.visible_instance_count


## One of the building's layers by name ("Windows", "Timber", ...), or null (tests).
func layer(called: String) -> VillageLayer:
	return get_node_or_null(called) as VillageLayer


func _add_trim(called: String, list: Array[Transform3D], parts: VillageParts, mesh: Mesh, far: Mesh, look: Material, shadows: bool) -> void:
	if list.is_empty():
		return
	var trim: VillageLayer = VillageLayer.new()
	trim.name = called
	trim.setup(list, parts.blocks, mesh, far, look, shadows)
	add_child(trim)
	_trim.append(trim)


# Things that aren't stacked: lanterns, smoke, the fire, signs, the tower's
# beacon, and what tall buildings have (VillageFittings).
func _add_extras(parts: VillageParts) -> void:
	var extras: Node3D = Node3D.new()
	extras.name = "Extras"  # shown once the building is finished
	add_child(extras)
	extras.add_child(_lights)
	_lights.build(parts.lamps, parts.chimneys)
	match kind:
		&"fire_pit":
			_lights.add_fire()
		&"lodge":
			var board: MeshInstance3D = ShapeKit.box(extras, Vector3(1.5, 0.4, 0.07), _keep(&"sign"), VillageBuildings.LODGE_SIGN)
			board.name = "Sign"
			ShapeKit.board_label(extras, board, "LODGE", 64)
		&"ice_tower":
			ShapeKit.sphere(extras, Vector3(0.24, 0.24, 0.24), ShapeKit.mat(Color(0.7, 0.95, 1.0), 0.2, 3.0),
					Vector3.UP * (VillageBuildings.height(kind) + 0.1))
	if kind in VillageTall.KINDS:
		_fittings = VillageFittings.new()
		_fittings.kind = kind
		extras.add_child(_fittings)


# A simple solid shape so players can't walk through the building (none for
# the flat town square).
func _add_body() -> void:
	if kind == &"town_square":
		return
	var body: StaticBody3D = StaticBody3D.new()
	body.name = "Body"
	body.collision_layer = PhysicsLayers.WORLD
	body.collision_mask = 0
	add_child(body)
	if kind in VillageTall.KINDS:
		VillageFittings.add_shapes(body, kind)
		return
	var shape: CollisionShape3D = CollisionShape3D.new()
	var h: float = VillageBuildings.height(kind)
	if kind == &"lodge" or kind == &"ice_house":
		var half: Vector2 = VillageHomes.LODGE if kind == &"lodge" else VillageHomes.HOUSE
		var box: BoxShape3D = BoxShape3D.new()
		box.size = Vector3(half.x * 2.0 + 0.1, h, half.y * 2.0 + 0.1)
		shape.shape = box
	else:
		var cyl: CylinderShape3D = CylinderShape3D.new()
		cyl.radius = VillageBuildings.footprint(kind) * (0.85 if kind != &"great_hall" else 0.7)
		cyl.height = h
		shape.shape = cyl
	shape.position = Vector3.UP * h * 0.5
	body.add_child(shape)


# A material that every building shares.
static func _keep(called: StringName) -> Material:
	if not _shared.has(called):
		match called:
			&"wood":
				_shared[called] = _look(WOOD, [&"wood", &"wood_normal", &"snow"])
			&"snow":
				_shared[called] = _look(SNOW, [&"snow"])
			&"sign":
				var sign: StandardMaterial3D = ShapeKit.mat(Color(0.75, 0.7, 0.65), 0.85)
				sign.albedo_texture = PICTURES[&"wood"]
				_shared[called] = sign
			_:
				var ice: StandardMaterial3D = ShapeKit.mat(Color(0.8, 0.9, 0.97), 0.06)
				ice.metallic_specular = 0.9
				ice.rim_enabled = true
				ice.rim = 0.8
				_shared[called] = ice
	return _shared[called]


static func _look(shader: Shader, pictures: Array[StringName]) -> ShaderMaterial:
	var look: ShaderMaterial = ShaderMaterial.new()
	look.shader = shader
	for picture: StringName in pictures:
		look.set_shader_parameter(picture, PICTURES[picture])
	return look
