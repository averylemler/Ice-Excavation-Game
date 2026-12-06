class_name IceChunk
extends StaticBody3D
## One piece of the ice block's surface: a mesh plus a matching collision shape.
## Built by IceBlock from IceMesher arrays. Must NOT change ice data.

var coord: Vector3i = Vector3i.ZERO

var _mesh_instance: MeshInstance3D = MeshInstance3D.new()
var _shape_node: CollisionShape3D = CollisionShape3D.new()
var _triangles: int = 0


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
## `faces` = IceMesher.collision_faces(arrays); pass it if already computed
## (worker threads do), otherwise it is computed here.
func apply_arrays(arrays: Array, faces: PackedVector3Array = PackedVector3Array()) -> void:
	_triangles = 0
	if arrays.is_empty():
		_mesh_instance.mesh = null
		_shape_node.shape = null
		_shape_node.disabled = true
		return
	var mesh: ArrayMesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_mesh_instance.mesh = mesh
	var shape: ConcavePolygonShape3D = ConcavePolygonShape3D.new()
	shape.set_faces(faces if not faces.is_empty() else IceMesher.collision_faces(arrays))
	_triangles = (arrays[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
	_shape_node.shape = shape
	_shape_node.disabled = false


## Triangle count, for the debug overlay.
func triangle_count() -> int:
	return _triangles
