extends RefCounted
## Makes models built by MeshForge (one mesh, with colours and finishes
## stored in its corners) fit for a .glb file: one piece per finish, each with
## a plain material. The chipped paint, wood grain and snow are drawn by the
## game's own shader and are left out. Dev tool. Must NOT change game state.

const SHADER: String = "res://core/look/worn_look.gdshader"

var _materials: Dictionary[String, StandardMaterial3D] = {}


## True for the material of a model built by MeshForge.
static func is_worn(material: Material) -> bool:
	return material is ShaderMaterial and (material as ShaderMaterial).shader.resource_path == SHADER


## Surface `s` of `mesh` as one mesh per finish, by its plain material.
func split(mesh: Mesh, s: int) -> Dictionary[Material, ArrayMesh]:
	var arrays: Array = mesh.surface_get_arrays(s)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var surfaces: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var extras: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV2]
	var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var tools: Dictionary[Material, SurfaceTool] = {}
	for i: int in range(0, index.size(), 3):  # all three corners of a triangle have the same finish
		var first: int = index[i]
		var look: Material = _material(colors[first], surfaces[first], extras[first].x)
		if not tools.has(look):
			tools[look] = SurfaceTool.new()
			tools[look].begin(Mesh.PRIMITIVE_TRIANGLES)
		for k: int in 3:
			tools[look].set_normal(normals[index[i + k]])
			tools[look].add_vertex(points[index[i + k]])
	var out: Dictionary[Material, ArrayMesh] = {}
	for look: Material in tools:
		tools[look].index()
		out[look] = tools[look].commit()
	return out


func _material(color: Color, surface: Vector2, glow: float) -> StandardMaterial3D:
	var solid: Color = Color(color, 1.0)
	var key: String = "%s %.2f %.2f %.1f" % [solid.to_html(false), surface.x, surface.y, glow]
	if not _materials.has(key):
		var m: StandardMaterial3D = StandardMaterial3D.new()
		m.albedo_color = solid
		m.metallic = surface.x
		m.roughness = surface.y
		if glow > 0.0:
			m.emission_enabled = true
			m.emission = solid
			m.emission_energy_multiplier = glow
		_materials[key] = m
	return _materials[key]
