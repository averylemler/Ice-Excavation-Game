class_name IceChunk
extends StaticBody3D
## One piece of the ice block's surface: a mesh plus a matching collision shape.
## Built by IceBlock from IceMesher arrays. Must NOT change ice data.

var coord: Vector3i = Vector3i.ZERO

var _mesh_instance: MeshInstance3D = MeshInstance3D.new()
var _shape_node: CollisionShape3D = CollisionShape3D.new()


## Creates child nodes. Call once right after new().
func setup(p_coord: Vector3i, material: Material) -> void:
	coord = p_coord
	name = "Chunk_%d_%d_%d" % [coord.x, coord.y, coord.z]
	collision_layer = PhysicsLayers.ICE
	collision_mask = 0
	_mesh_instance.material_override = material
	add_child(_mesh_instance)
	add_child(_shape_node)


## Swaps in a freshly built mesh (empty arrays = no surface in this chunk).
func apply_arrays(arrays: Array) -> void:
	if arrays.is_empty():
		_mesh_instance.mesh = null
		_shape_node.shape = null
		_shape_node.disabled = true
		return
	var mesh: ArrayMesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_mesh_instance.mesh = mesh
	var shape: ConcavePolygonShape3D = ConcavePolygonShape3D.new()
	shape.set_faces(IceMesher.collision_faces(arrays))
	_shape_node.shape = shape
	_shape_node.disabled = false


## Triangle count, for the debug overlay.
func triangle_count() -> int:
	var mesh: Mesh = _mesh_instance.mesh
	if mesh == null:
		return 0
	var arrays: Array = mesh.surface_get_arrays(0)
	return (arrays[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
