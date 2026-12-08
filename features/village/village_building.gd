class_name VillageBuilding
extends Node3D
## One building in the igloo village: its ice blocks drawn with a MultiMesh
## in the colour of the ice it was made of, a solid shape to bump into, and
## (sometimes) a bear family out front. Built up block by block with
## set_progress(). Cosmetic. Must NOT change game state.

var kind: StringName = &"igloo"
var grade: int = 0

var _multi: MultiMeshInstance3D = MultiMeshInstance3D.new()
var _count: int = 0
var _family: Node3D = null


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
	mm.instance_count = _count
	for i: int in _count:
		mm.set_instance_transform(i, blocks[i])
	_multi.multimesh = mm
	var m: StandardMaterial3D = ShapeKit.mat(color, 0.25, glow)
	m.metallic_specular = 0.8
	m.rim_enabled = true
	m.rim = 0.4
	_multi.material_override = m
	_multi.name = "Blocks"
	add_child(_multi)
	_add_doorway(color)
	_add_body()


## Shows the first `fraction` of the blocks (0 = nothing yet, 1 = finished).
func set_progress(fraction: float) -> void:
	_multi.multimesh.visible_instance_count = clampi(roundi(fraction * _count), 0, _count)
	var done: bool = fraction >= 1.0
	for child: Node in get_children():
		if child.name == &"Doorway" or child.name == &"Body":
			(child as Node3D).visible = done
	if _family != null:
		_family.visible = done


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


## Number of blocks in the finished building (tests, debug).
func block_count() -> int:
	return _count


func _add_doorway(color: Color) -> void:
	var r: float = VillageBuildings.footprint(kind)
	var dark: StandardMaterial3D = ShapeKit.mat(color.darkened(0.75), 1.0)
	var door: MeshInstance3D
	if kind == &"ice_house":
		door = ShapeKit.box(self, Vector3(0.55, 1.05, 0.05), dark, Vector3(0.0, 0.53, 1.12))
	elif kind == &"tower":
		door = ShapeKit.box(self, Vector3(0.5, 1.0, 0.05), dark, Vector3(0.0, 0.5, r - 0.05))
	else:
		var front: float = r - 0.15 + (0.55 if kind == &"igloo" else 0.75)
		door = ShapeKit.sphere(self, Vector3(0.7, 0.85, 0.05), dark, Vector3(0.0, 0.12, front + 0.05))
	door.name = "Doorway"


# A simple solid shape so players can't walk through the building.
func _add_body() -> void:
	var body: StaticBody3D = StaticBody3D.new()
	body.name = "Body"
	body.collision_layer = PhysicsLayers.WORLD
	body.collision_mask = 0
	var shape: CollisionShape3D = CollisionShape3D.new()
	var cyl: CylinderShape3D = CylinderShape3D.new()
	cyl.radius = VillageBuildings.footprint(kind) * 0.85
	cyl.height = VillageBuildings.height(kind)
	shape.shape = cyl
	shape.position = Vector3.UP * cyl.height * 0.5
	body.add_child(shape)
	add_child(body)
