class_name IceChunk
extends StaticBody3D
## One piece of the ice block's surface: a mesh, a matching detailed collision
## shape (layer ICE, for aiming tools) and a coarser one players walk on
## (layer ICE_WALK, child body "Walk"; see BUGS B-006).
## Built by PitTerrain from IceMesher arrays. Must NOT change ice data.

var coord: Vector3i = Vector3i.ZERO

var _mesh_instance: MeshInstance3D = MeshInstance3D.new()
var _shape_node: CollisionShape3D = CollisionShape3D.new()
var _triangles: int = 0
var _walk_body: StaticBody3D = StaticBody3D.new()
var _walk_shape: CollisionShape3D = CollisionShape3D.new()


## Creates child nodes. Call once right after new().
func setup(p_coord: Vector3i, material: Material) -> void:
	coord = p_coord
	name = "Chunk_%d_%d_%d" % [coord.x, coord.y, coord.z]
	collision_layer = PhysicsLayers.ICE
	collision_mask = 0
	_mesh_instance.material_override = material
	# Ice lets light through: no hard black shadows from every jagged chip
	# (they looked like dark holes, BUGS B-013), and no shadow pass for the
	# pit's 300,000+ ice triangles (a big part of the lag deep in the pit).
	_mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_mesh_instance)
	add_child(_shape_node)
	_walk_body.name = "Walk"
	_walk_body.collision_layer = PhysicsLayers.ICE_WALK
	_walk_body.collision_mask = 0
	_walk_body.add_child(_walk_shape)
	add_child(_walk_body)


## Swaps in a freshly built mesh (empty arrays = no surface in this chunk).
## `faces` = IceMesher.collision_faces(arrays); pass it if already computed
## (worker threads do), otherwise it is computed here. `walk_faces` =
## IceMesher.build_walk_faces() for this chunk (empty = nothing to walk on).
func apply_arrays(arrays: Array, faces: PackedVector3Array = PackedVector3Array(),
		walk_faces: PackedVector3Array = PackedVector3Array()) -> void:
	_triangles = 0
	if walk_faces.is_empty():
		_walk_shape.shape = null
		_walk_shape.disabled = true
	else:
		var walk: ConcavePolygonShape3D = ConcavePolygonShape3D.new()
		walk.set_faces(walk_faces)
		_walk_shape.shape = walk
		_walk_shape.disabled = false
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


## Draws the mesh only within `metres` of the camera, fading out over the
## last fifth (0 = always draw). The pit uses it for buried find hollows.
func set_draw_distance(metres: float) -> void:
	_mesh_instance.visibility_range_end = metres
	_mesh_instance.visibility_range_end_margin = metres * 0.2
	_mesh_instance.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF \
			if metres > 0.0 else GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED


## Shows or hides the mesh only (collision stays): PitAirMap hides ice
## around sealed pockets the camera can't see (BUGS B-033).
func set_drawn(on: bool) -> void:
	if _mesh_instance.visible != on:
		_mesh_instance.visible = on


## True if the mesh is drawn (see set_drawn).
func is_drawn() -> bool:
	return _mesh_instance.visible


## True if the mesh is only drawn near the camera (set_draw_distance > 0).
func is_distance_limited() -> bool:
	return _mesh_instance.visibility_range_end > 0.0


## Triangle count, for the debug overlay.
func triangle_count() -> int:
	return _triangles
