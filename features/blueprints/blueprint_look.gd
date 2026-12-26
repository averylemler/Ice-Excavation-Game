class_name BlueprintLook
## Dresses a machine's model as a blueprint (Avery): a glowing, see-through
## blue outline above a cut plane, and the machine's own colours below it,
## so the machine fills in from the bottom up (or along a belt) as ice goes
## in. Also the placing preview (all ghost, red where it can't go).
## Looks only. Must NOT change game state.

const GHOST_TINT: Color = Color(0.25, 0.85, 1.0, 1.0)
const BAD_TINT: Color = Color(1.0, 0.3, 0.25, 1.0)

const _SOLID_SHADER: Shader = preload("res://features/blueprints/blueprint_solid.gdshader")
const _GHOST_SHADER: Shader = preload("res://features/blueprints/blueprint_ghost.gdshader")

static var _ghost: ShaderMaterial = null
static var _solids: Dictionary[int, ShaderMaterial] = {}


## Makes every mesh under `root` the see-through outline (shadows off).
static func make_ghost(root: Node3D) -> void:
	if _ghost == null:
		_ghost = ShaderMaterial.new()
		_ghost.shader = _GHOST_SHADER
	for mesh: GeometryInstance3D in _meshes(root):
		mesh.material_override = _ghost
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Gives every mesh under `root` a copy of its own material that is cut
## away above the cut plane (set_cut).
static func make_solid(root: Node3D) -> void:
	for mesh: GeometryInstance3D in _meshes(root):
		var source: Material = mesh.material_override
		if source == null and mesh is MeshInstance3D and (mesh as MeshInstance3D).mesh != null:
			source = (mesh as MeshInstance3D).mesh.surface_get_material(0)
		mesh.material_override = _solid_for(source)


## Sets the cut plane (world: points p with p . normal > distance are not
## built yet) on every mesh under `root`.
static func set_cut(root: Node3D, normal: Vector3, distance: float) -> void:
	for mesh: GeometryInstance3D in _meshes(root):
		mesh.set_instance_shader_parameter(&"clip_plane", Vector4(normal.x, normal.y, normal.z, distance))


## Tints the outline under `root` (GHOST_TINT, or BAD_TINT where it can't go).
static func set_tint(root: Node3D, tint: Color) -> void:
	for mesh: GeometryInstance3D in _meshes(root):
		mesh.set_instance_shader_parameter(&"tint", tint)


## The box (in `root`'s own space) around every mesh under it.
static func bounds(root: Node3D) -> AABB:
	var box: AABB = AABB()
	var first: bool = true
	for mesh: GeometryInstance3D in _meshes(root):
		var local: Transform3D = root.global_transform.affine_inverse() * mesh.global_transform \
				if root.is_inside_tree() else _path_transform(root, mesh)
		var part: AABB = local * mesh.get_aabb()
		box = part if first else box.merge(part)
		first = false
	return box


static func _solid_for(source: Material) -> ShaderMaterial:
	var key: int = source.get_instance_id() if source != null else 0
	if _solids.has(key):
		return _solids[key]
	var m: ShaderMaterial = ShaderMaterial.new()
	m.shader = _SOLID_SHADER
	var standard: BaseMaterial3D = source as BaseMaterial3D
	if standard != null:
		m.set_shader_parameter(&"albedo", standard.albedo_color)
		m.set_shader_parameter(&"metallic", standard.metallic)
		m.set_shader_parameter(&"roughness", standard.roughness)
		if standard.emission_enabled:
			m.set_shader_parameter(&"emission", Vector3(standard.emission.r, standard.emission.g,
					standard.emission.b) * standard.emission_energy_multiplier)
	var worn: ShaderMaterial = source as ShaderMaterial
	if worn != null and worn.shader == MeshForge.MACHINE.shader:  # built by MeshForge: its colours are in the mesh
		m.set_shader_parameter(&"from_forge", true)
		for part: StringName in [&"detail", &"wear", &"grime", &"snow", &"bare_metal"]:
			m.set_shader_parameter(part, worn.get_shader_parameter(part))
	_solids[key] = m
	return m


static func _meshes(root: Node) -> Array[GeometryInstance3D]:
	var out: Array[GeometryInstance3D] = []
	if root is GeometryInstance3D:
		out.append(root as GeometryInstance3D)
	for child: Node in root.get_children():
		out.append_array(_meshes(child))
	return out


# `node`'s transform in `root`'s space, for a model not in the tree yet.
static func _path_transform(root: Node3D, node: Node3D) -> Transform3D:
	var t: Transform3D = Transform3D.IDENTITY
	var at: Node = node
	while at != null and at != root:
		if at is Node3D:
			t = (at as Node3D).transform * t
		at = at.get_parent()
	return t
