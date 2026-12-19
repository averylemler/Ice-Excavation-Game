class_name IceBlockView
extends Interactable
## One loose ice block in the world (pit space, under the PitTerrain): its
## mesh, a collision shape tools aim at and players stand on, the "Press E"
## prompt to pick it up (or why it is too heavy, with its weight; a sign over
## every block was too busy once a block was sawn into pieces). Pressing E asks IceBlockService.request_pick_up(). Rebuilt by
## PitSiteSawing whenever its block moves. Must NOT change any state.

var block_id: int = -1

var _service: IceBlockService = null
var _mesh: MeshInstance3D = MeshInstance3D.new()
var _shape: CollisionShape3D = CollisionShape3D.new()


func _ready() -> void:
	super()
	collision_layer = PhysicsLayers.ICE | PhysicsLayers.ICE_WALK | PhysicsLayers.INTERACTABLE
	interacted.connect(func() -> void: _service.request_pick_up(block_id))


## Shows `block`, drawn with the ice's material.
func show_block(service: IceBlockService, block: IceBlock, material: Material) -> void:
	_service = service
	block_id = block.id
	name = "IceBlock_%d" % block.id
	set_meta(&"ice_block_id", block.id)
	if _mesh.get_parent() == null:
		_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_mesh)
		add_child(_shape)
	_mesh.material_override = material
	var cells: Vector3i = block.grid.cell_count()
	var arrays: Array = IceMesher.build_region(block.grid, Vector3i.ZERO, maxi(cells.x, maxi(cells.y, cells.z)))
	if arrays.is_empty():
		_mesh.mesh = null
		_shape.shape = null
		return
	var mesh: ArrayMesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_mesh.mesh = mesh
	var shape: ConcavePolygonShape3D = ConcavePolygonShape3D.new()
	shape.set_faces(IceMesher.collision_faces(arrays))
	_shape.shape = shape
	var weight: String = IceWeight.text(block.litres)
	var light: bool = service.can_carry(block.litres)
	prompt = "Press E to pick up this ice block (%s)" % weight if light else \
			"Too heavy to carry (%s): saw it into pieces under %s" % [weight, IceWeight.text(service.config.carry_max_litres)]
