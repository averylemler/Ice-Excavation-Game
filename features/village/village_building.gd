class_name VillageBuilding
extends Node3D
## One building in Bearville: its ice blocks drawn with a MultiMesh
## in the colour of the ice it was made of, a solid shape to bump into, and
## (sometimes) a bear family out front. Built up block by block with
## set_progress(); a building can stand partly built for a while (the bear
## adds to it with every sale). Cosmetic. Must NOT change game state.

## The last block went on (also for buildings shown finished at once).
signal finished()

const TALL_ICE: Shader = preload("res://features/village/tall_ice.gdshader")
const WINDOW_PANE: Shader = preload("res://features/village/window_pane.gdshader")
## Tall buildings: how much darker (0..1) their darkest blocks are than the lightest.
const SHADES: float = 0.22
## Window glass by day, in light and in dark ice.
const DARK_GLASS: Color = Color(0.16, 0.24, 0.36)
const PALE_GLASS: Color = Color(0.42, 0.56, 0.7)
## How far out (m) the crystal tower's door is.
const CRYSTAL_DOOR: float = 3.1

var kind: StringName = &"igloo"
var grade: int = 0
## Share of the blocks shown (0..1).
var progress: float = 0.0

var _multi: MultiMeshInstance3D = MultiMeshInstance3D.new()
var _count: int = 0
var _family: Node3D = null
var _door_mat: StandardMaterial3D = null
# Only tall buildings (VillageTall) have these.
var _panes: MultiMeshInstance3D = null
# Panes in place once so many blocks are up: how many blocks lie below each pane.
var _pane_after: PackedInt32Array = PackedInt32Array()
var _fittings: VillageFittings = null


## Makes the blocks for `p_kind` in `color`. glow > 0 makes them shine a bit.
func setup(p_kind: StringName, p_grade: int, color: Color, glow: float) -> void:
	kind = p_kind
	grade = p_grade
	var blocks: Array[Transform3D] = VillageBuildings.blocks(kind)
	_count = blocks.size()
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var box: BoxMesh = BoxMesh.new()
	box.size = Vector3.ONE
	mm.mesh = box
	mm.use_colors = is_tall()  # each block a slightly different shade
	mm.instance_count = _count
	for i: int in _count:
		mm.set_instance_transform(i, blocks[i])
		if mm.use_colors:
			mm.set_instance_color(i, Color.WHITE.darkened(SHADES * _random(i)))
	_multi.multimesh = mm
	_multi.name = "Blocks"
	add_child(_multi)
	if is_tall():
		_add_panes(blocks)
	_add_doorway(color)
	_add_body()
	set_ice(grade, color, glow)


## Recolours the building for `p_grade` ice (a partly built building takes
## the colour of the deepest ice sold for it so far).
func set_ice(p_grade: int, color: Color, glow: float) -> void:
	grade = p_grade
	if _door_mat != null:
		_door_mat.albedo_color = color.darkened(0.75)
	if is_tall():
		var ice: ShaderMaterial = ShaderMaterial.new()
		ice.shader = TALL_ICE
		ice.set_shader_parameter(&"albedo", color)
		ice.set_shader_parameter(&"glow", glow)
		_multi.material_override = ice
		if _panes != null:  # pale glass in dark ice, so the windows show by day too
			(_panes.material_override as ShaderMaterial).set_shader_parameter(&"glass",
					PALE_GLASS if color.get_luminance() < 0.25 else DARK_GLASS)
		return
	var m: StandardMaterial3D = ShapeKit.mat(color, 0.25, glow)
	m.metallic_specular = 0.8
	m.rim_enabled = true
	m.rim = 0.4
	_multi.material_override = m


## Shows the first `fraction` of the blocks (0 = nothing yet, 1 = finished).
func set_progress(fraction: float) -> void:
	var was_done: bool = progress >= 1.0
	progress = clampf(fraction, 0.0, 1.0)
	_multi.multimesh.visible_instance_count = blocks_at(progress)
	if _panes != null:  # windows go in as the walls pass them
		_panes.multimesh.visible_instance_count = _pane_after.bsearch(blocks_at(progress), false)
	var done: bool = progress >= 1.0
	for child: Node in get_children():
		if child.name in [&"Doorway", &"Extras", &"Body"]:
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


## True for the tall buildings and the stadium, which have windows or fittings.
func is_tall() -> bool:
	return kind in VillageTall.KINDS


## Lights the windows for `darkness` (0 = day, 1 = night) and sets the clock
## to `hours` (0..24), if it has any.
func show_time(darkness: float, hours: float) -> void:
	if _panes != null:
		(_panes.material_override as ShaderMaterial).set_shader_parameter(&"night", darkness)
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
	return _multi.multimesh.visible_instance_count


# The windows: glass by day, some of them lit at night (window_pane.gdshader).
func _add_panes(blocks: Array[Transform3D]) -> void:
	var panes: Array[Transform3D] = VillageTall.panes(kind)
	if panes.is_empty():
		return
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = BoxMesh.new()
	mm.instance_count = panes.size()
	var below: int = 0
	for i: int in panes.size():
		mm.set_instance_transform(i, panes[i])
		mm.set_instance_custom_data(i, Color(_random(i + 7919), 0.0, 0.0))
		while below < blocks.size() and blocks[below].origin.y < panes[i].origin.y:
			below += 1
		_pane_after.append(below)
	_panes = MultiMeshInstance3D.new()
	_panes.name = "Windows"
	_panes.multimesh = mm
	_panes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var glass: ShaderMaterial = ShaderMaterial.new()
	glass.shader = WINDOW_PANE
	_panes.material_override = glass
	add_child(_panes)


# A number 0..1 that is always the same for block or window `i`.
func _random(i: int) -> float:
	return fposmod(sin(i * 12.9898 + hash(kind) % 1000) * 43758.5453, 1.0)


func _add_doorway(color: Color) -> void:
	var dark: StandardMaterial3D = ShapeKit.mat(color.darkened(0.75), 1.0)
	_door_mat = dark
	var door: MeshInstance3D = null
	if VillageTall.HALF.has(kind) or kind == &"crystal_tower":
		var out: float = VillageTall.HALF[kind].y if VillageTall.HALF.has(kind) else CRYSTAL_DOOR
		door = ShapeKit.box(self, Vector3(1.1, VillageStoreys.STOREY - VillageStoreys.BAND, 0.1), dark,
				Vector3(0.0, (VillageStoreys.STOREY - VillageStoreys.BAND) * 0.5, out))
	match kind:
		&"ice_house":
			door = ShapeKit.box(self, Vector3(0.55, 1.05, 0.05), dark, Vector3(0.0, 0.53, 1.12))
		&"lodge":
			door = ShapeKit.box(self, Vector3(0.55, 1.05, 0.05), dark, Vector3(0.0, 0.53, 1.42))
		&"tower", &"ice_tower":
			door = ShapeKit.box(self, Vector3(0.5, 1.0, 0.05), dark, Vector3(0.0, 0.5, VillageBuildings.footprint(kind) - 0.1))
		&"igloo", &"big_igloo", &"great_hall":
			var dome: Vector2 = {&"igloo": Vector2(1.25, 0.55), &"big_igloo": Vector2(1.75, 0.8),
					&"great_hall": Vector2(2.0, 0.8)}[kind]
			door = ShapeKit.sphere(self, Vector3(0.7, 0.85, 0.05), dark, Vector3(0.0, 0.12, dome.x - 0.1 + dome.y))
	if door != null:
		door.name = "Doorway"
	_add_extras()


# Things that aren't ice: the fire, the lodge's sign, the tower's beacon.
func _add_extras() -> void:
	var extras: Node3D = Node3D.new()
	extras.name = "Extras"  # shown once the building is finished
	match kind:
		&"fire_pit":
			var wood: StandardMaterial3D = ShapeKit.mat(Color(0.35, 0.22, 0.12), 0.9)
			for a: float in [0.0, 1.05, 2.1]:
				var log_mesh: MeshInstance3D = ShapeKit.stick(extras, Vector3(cos(a) * 0.45, 0.12, sin(a) * 0.45),
						Vector3(-cos(a) * 0.45, 0.12, -sin(a) * 0.45), 0.07, wood)
				log_mesh.name = "Log"
			ShapeKit.cylinder(extras, 0.0, 0.3, 0.7, ShapeKit.mat(Color(1.0, 0.55, 0.15), 0.5, 3.0), Vector3(0.0, 0.5, 0.0))
			ShapeKit.cylinder(extras, 0.0, 0.17, 0.45, ShapeKit.mat(Color(1.0, 0.85, 0.3), 0.5, 4.0), Vector3(0.0, 0.45, 0.0))
			var light: OmniLight3D = OmniLight3D.new()
			light.light_color = Color(1.0, 0.6, 0.25)
			light.light_energy = 2.0
			light.omni_range = 7.0
			light.position = Vector3.UP * 0.9
			extras.add_child(light)
		&"lodge":
			var board: MeshInstance3D = ShapeKit.box(extras, Vector3(1.4, 0.4, 0.06), ShapeKit.mat(Color(0.45, 0.3, 0.18), 0.9),
					Vector3(0.0, 1.45, 1.48))
			board.name = "Sign"
			ShapeKit.board_label(extras, board, "LODGE", 64)
		&"ice_tower":
			ShapeKit.sphere(extras, Vector3(0.3, 0.3, 0.3), ShapeKit.mat(Color(0.7, 0.95, 1.0), 0.2, 3.0),
					Vector3.UP * (VillageBuildings.height(kind) + 0.35))
	if is_tall():
		_fittings = VillageFittings.new()
		_fittings.kind = kind
		extras.add_child(_fittings)
	add_child(extras)


# A simple solid shape so players can't walk through the building (none for
# the flat town square).
func _add_body() -> void:
	if kind == &"town_square":
		return
	var body: StaticBody3D = StaticBody3D.new()
	body.name = "Body"
	body.collision_layer = PhysicsLayers.WORLD
	body.collision_mask = 0
	if is_tall():
		VillageFittings.add_shapes(body, kind)
		add_child(body)
		return
	var shape: CollisionShape3D = CollisionShape3D.new()
	var h: float = VillageBuildings.height(kind)
	if kind == &"lodge" or kind == &"ice_house":
		var box: BoxShape3D = BoxShape3D.new()
		box.size = Vector3(5.1, h, 2.9) if kind == &"lodge" else Vector3(2.7, h, 2.3)
		shape.shape = box
	else:
		var cyl: CylinderShape3D = CylinderShape3D.new()
		cyl.radius = VillageBuildings.footprint(kind) * (0.85 if kind != &"great_hall" else 0.7)
		cyl.height = h
		shape.shape = cyl
	shape.position = Vector3.UP * h * 0.5
	body.add_child(shape)
	add_child(body)
