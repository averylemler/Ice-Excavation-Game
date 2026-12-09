class_name PitSurface
extends Node3D
## Draws the untouched, flat top of the pit cheaply: one quad per chunk column
## instead of a full chunk mesh, in a single mesh and two collision shapes
## (layer ICE for tools, ICE_WALK for walking). As soon as a column's surface
## chunk gets a real mesh (someone dug near it), its quad is left out.
## Columns outside the round rim get no quad; columns on the rim keep theirs
## (hidden under the snowy ground outside) until their real mesh is in.
## The quads line up exactly with real chunk meshes (surface nets vertices of a
## flat surface sit at cell centres).
## A second sheet in `bottom` mode draws the ice's flat underside the same way
## (seen from the chamber cave below, facing down).
## Must NOT change ice data.

var _columns: Vector2i = Vector2i.ZERO
var _surface_row: int = 0
var _bottom: bool = false
var _meshed: Dictionary[Vector2i, bool] = {}
var _surface_y: float = 0.0
var _cell: float = 0.06
var _chunk_cells: int = 16
var _last_point: Vector2i = Vector2i.ZERO
var _shade: float = 0.0
## PitOutline state of each column's chunk in the sheet's row: outside the rim = no quad.
var _states: PackedByteArray = PackedByteArray()
var _mesh: MeshInstance3D = MeshInstance3D.new()
var _tool_body: StaticBody3D = StaticBody3D.new()
var _tool_shape: CollisionShape3D = CollisionShape3D.new()
var _walk_body: StaticBody3D = StaticBody3D.new()
var _walk_shape: CollisionShape3D = CollisionShape3D.new()


func _ready() -> void:
	name = "Underside" if _bottom else "Surface"
	add_child(_mesh)
	_tool_body.collision_layer = PhysicsLayers.ICE
	_tool_body.collision_mask = 0
	_tool_body.add_child(_tool_shape)
	add_child(_tool_body)
	_walk_body.collision_layer = PhysicsLayers.ICE_WALK
	_walk_body.collision_mask = 0
	_walk_body.add_child(_walk_shape)
	add_child(_walk_body)


## Makes this the underside sheet (call before adding it to the tree).
func make_bottom() -> void:
	_bottom = true


## Starts with every column flat.
func setup(volume: PitVolume, material: Material) -> void:
	_mesh.material_override = material
	_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF  # see IceChunk.setup
	_cell = volume.cell_size
	_chunk_cells = volume.chunk_cells
	var shades: PackedFloat32Array = volume.rules.layer_shades
	if _bottom:
		_surface_y = (volume.floor_row() + 0.5) * _cell
		_shade = shades[shades.size() - 1] if not shades.is_empty() else 1.0
	else:
		_surface_y = volume.surface_y
		_shade = shades[0] if not shades.is_empty() else 0.0
	_surface_row = floori(_surface_y / _cell) / _chunk_cells
	_columns = Vector2i(volume.chunk_count.x, volume.chunk_count.z)
	_last_point = Vector2i(volume.points.x - 1, volume.points.z - 1)
	_states.resize(_columns.x * _columns.y)
	for cz: int in _columns.y:
		for cx: int in _columns.x:
			_states[cx + _columns.x * cz] = volume.chunk_state(Vector3i(cx, _surface_row, cz))
	_meshed.clear()
	rebuild()


## Notes that this chunk now has a real mesh. Returns true if a flat quad must
## go (call rebuild()).
func mark_meshed(chunk: Vector3i) -> bool:
	var column: Vector2i = Vector2i(chunk.x, chunk.z)
	if chunk.y != _surface_row or _meshed.has(column):
		return false
	_meshed[column] = true
	return true


## Number of columns still drawn as flat quads (debug overlay).
func flat_count() -> int:
	return _columns.x * _columns.y - _meshed.size()


## Rebuilds the sheet from the columns that are still flat.
func rebuild() -> void:
	var verts: PackedVector3Array = PackedVector3Array()
	var faces: PackedVector3Array = PackedVector3Array()
	# The walk quads reach a little under the neighbouring chunk meshes: walk
	# meshes are coarser (IceMesher.WALK_STRIDE) and stop half a coarse cell
	# from their chunk's edge, half a fine cell short of where this sheet
	# began, which left a slit along every sheet edge (B-017). Just enough to
	# close it: more overlap made walking in dug holes slower.
	var walk: PackedVector3Array = PackedVector3Array()
	var grow: float = _cell * 0.75
	var lo_limit: float = 0.5 * _cell
	var hi_limit: Vector2 = (Vector2(_last_point) - Vector2.ONE * 0.5) * _cell
	for cz: int in _columns.y:
		for cx: int in _columns.x:
			if _meshed.has(Vector2i(cx, cz)) or _states[cx + _columns.x * cz] == PitOutline.OUTSIDE:
				continue
			var x0: float = maxf((cx * _chunk_cells - 0.5) * _cell, lo_limit)
			var z0: float = maxf((cz * _chunk_cells - 0.5) * _cell, lo_limit)
			var x1: float = minf(((cx + 1) * _chunk_cells - 0.5) * _cell, hi_limit.x)
			var z1: float = minf(((cz + 1) * _chunk_cells - 0.5) * _cell, hi_limit.y)
			if x1 <= x0 or z1 <= z0:
				continue
			# Clockwise seen from above (below for the underside) = front face in Godot.
			var a: Vector3 = Vector3(x0, _surface_y, z0)
			var b: Vector3 = Vector3(x1, _surface_y, z0)
			var c: Vector3 = Vector3(x1, _surface_y, z1)
			var d: Vector3 = Vector3(x0, _surface_y, z1)
			if _bottom:
				faces.append_array(PackedVector3Array([a, c, b, a, d, c]))
			else:
				faces.append_array(PackedVector3Array([a, b, c, a, c, d]))
			var wa: Vector3 = a + Vector3(-grow, 0.0, -grow)
			var wb: Vector3 = b + Vector3(grow, 0.0, -grow)
			var wc: Vector3 = c + Vector3(grow, 0.0, grow)
			var wd: Vector3 = d + Vector3(-grow, 0.0, grow)
			walk.append_array(PackedVector3Array([wa, wb, wc, wa, wc, wd]))
	verts = faces
	if verts.is_empty():
		_mesh.mesh = null
		_tool_shape.shape = null
		_walk_shape.shape = null
		return
	var normals: PackedVector3Array = PackedVector3Array()
	normals.resize(verts.size())
	normals.fill(Vector3.DOWN if _bottom else Vector3.UP)
	var colors: PackedColorArray = PackedColorArray()
	colors.resize(verts.size())
	colors.fill(Color(0.0, _shade, 1.0, 1.0))  # blue 1 = open (no crease)
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	var mesh: ArrayMesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_mesh.mesh = mesh
	var tool_shape: ConcavePolygonShape3D = ConcavePolygonShape3D.new()
	tool_shape.set_faces(faces)
	_tool_shape.shape = tool_shape
	var walk_shape: ConcavePolygonShape3D = ConcavePolygonShape3D.new()
	walk_shape.set_faces(walk)
	_walk_shape.shape = walk_shape
